defmodule Rbtz.CredoChecks.Warning.UnhandledInfoMessageTest do
  use Credo.Test.Case, async: true

  alias Rbtz.CredoChecks.Warning.UnhandledInfoMessage

  test "exposes metadata from `use Credo.Check`" do
    assert UnhandledInfoMessage.id() |> is_binary()
    assert UnhandledInfoMessage.category() |> is_atom()
    assert UnhandledInfoMessage.base_priority() |> is_atom()
    assert UnhandledInfoMessage.explanations()[:check] |> is_binary()
    assert UnhandledInfoMessage.param_defaults() |> is_list()
    assert UnhandledInfoMessage.param_names() |> is_list()
  end

  defp run(source) do
    source
    |> to_source_file()
    |> run_check(UnhandledInfoMessage)
  end

  test "flags a message sent to self that no `handle_info/2` clause matches" do
    """
    defmodule MyAppWeb.ClockLive do
      use MyAppWeb, :live_view

      def mount(_params, _session, socket) do
        Process.send_after(self(), :tick, 1_000)
        {:ok, socket}
      end

      def handle_info(:tock, socket), do: {:noreply, socket}
    end
    """
    |> run()
    |> assert_issue(fn issue ->
      assert issue.line_no == 5
      assert issue.trigger == "Process.send_after"
      assert issue.message =~ "`:tick`"
    end)
  end

  test "flags each send form and tuple shape" do
    """
    defmodule MyApp.Worker do
      use GenServer

      def init(state) do
        send(self(), {:load, 1})
        Process.send(self(), {:load, 1, 2}, [])
        :timer.send_interval(1_000, :poll)
        :timer.send_after(1_000, {:retry, 3})
        send(self(), {:other, 1})
        {:ok, state}
      end

      def handle_info({:load, id}, state) when is_integer(id), do: {:noreply, state}
      def handle_info({:retry, _attempt, _extra}, state), do: {:noreply, state}
      def handle_info({:"DOWN", _, _, _, _}, state), do: {:noreply, state}
      def handle_info(%{event: "x"}, state), do: {:noreply, state}
      def handle_info({_tag, 1, 2, 3}, state), do: {:noreply, state}
    end

    """
    |> run()
    |> assert_issues(fn issues ->
      assert issues |> Enum.map(& &1.line_no) |> Enum.sort() == [6, 7, 8, 9]
    end)
  end

  test "flags a PubSub subscription in a module without `handle_info/2`" do
    """
    defmodule MyAppWeb.FeedLive do
      use Phoenix.LiveView

      def mount(_params, _session, socket) do
        if connected?(socket), do: Phoenix.PubSub.subscribe(MyApp.PubSub, "feed")
        MyAppWeb.Endpoint.subscribe("posts")
        {:ok, socket}
      end
    end
    """
    |> run()
    |> assert_issues(fn issues ->
      assert issues |> Enum.map(& &1.line_no) |> Enum.sort() == [5, 6]
      assert hd(issues).message =~ "subscribes"
    end)

    """
    defmodule MyAppWeb.TickerLive do
      use MyAppWeb, :live_view

      def mount(_params, _session, socket) do
        Phoenix.PubSub.subscribe(MyApp.PubSub, "ticker")
        {:ok, socket}
      end
    end
    """
    |> run()
    |> assert_issue()
  end

  test "does not flag matched messages, catch-alls, unknown shapes, or other processes" do
    """
    defmodule MyAppWeb.ClockLive do
      use MyAppWeb, :live_view

      def mount(_params, _session, socket) do
        Phoenix.PubSub.subscribe(MyApp.PubSub, "clock")
        send(self(), :tick)
        send(self(), {:tick, 1})
        send(self(), message())
        send(socket.assigns.parent, :done)
        Process.send_after(self(), {:refresh, :all}, 100)
        send(self(), {:batch, 1, 2, 3})
        {:ok, socket}
      end

      def handle_info(:tick, socket), do: {:noreply, socket}
      def handle_info({:tick, _} = msg, socket), do: {:noreply, assign(socket, msg: msg)}
      def handle_info({:refresh, scope}, socket) when is_atom(scope), do: {:noreply, socket}
      def handle_info({_tag, _, _, _}, socket), do: {:noreply, socket}
    end

    defmodule MyApp.Worker do
      use GenServer

      def init(state) do
        send(self(), {:anything, 1, 2})
        {:ok, state}
      end

      def handle_info(_message, state), do: {:noreply, state}
    end

    defmodule MyAppWeb.FormComponent do
      use MyAppWeb, :live_component

      def handle_event("save", _params, socket) do
        send(self(), {:saved, socket.assigns.id})
        {:noreply, socket}
      end
    end

    defmodule MyApp.Notifier do
      def notify, do: send(self(), :notified)
    end

    defmodule MyApp.Idle do
      use GenServer
    end
    """
    |> run()
    |> refute_issues()
  end
end
