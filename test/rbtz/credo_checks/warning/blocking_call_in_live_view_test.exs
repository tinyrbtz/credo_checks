defmodule Rbtz.CredoChecks.Warning.BlockingCallInLiveViewTest do
  use Credo.Test.Case, async: true

  alias Rbtz.CredoChecks.Warning.BlockingCallInLiveView

  test "exposes metadata from `use Credo.Check`" do
    assert BlockingCallInLiveView.id() |> is_binary()
    assert BlockingCallInLiveView.category() |> is_atom()
    assert BlockingCallInLiveView.base_priority() |> is_atom()
    assert BlockingCallInLiveView.explanations()[:check] |> is_binary()
    assert BlockingCallInLiveView.param_defaults() |> is_list()
    assert BlockingCallInLiveView.param_names() |> is_list()
  end

  defp run(source, params \\ []) do
    source
    |> to_source_file()
    |> run_check(BlockingCallInLiveView, params)
  end

  test "flags an HTTP call in `handle_event/3`" do
    """
    defmodule MyAppWeb.WeatherLive do
      use MyAppWeb, :live_view

      def handle_event("refresh", _params, socket) do
        {:noreply, assign(socket, weather: Req.get!(socket.assigns.url).body)}
      end
    end
    """
    |> run()
    |> assert_issue(fn issue ->
      assert issue.line_no == 5
      assert issue.trigger == "Req.get!"
      assert issue.message =~ "`start_async/3`"
    end)
  end

  test "flags sleeps, awaits, and receives without `after` in every callback" do
    """
    defmodule MyAppWeb.WeatherLive do
      use Phoenix.LiveView

      def mount(_params, _session, socket) do
        Process.sleep(100)
        {:ok, socket}
      end

      def handle_params(_params, _uri, socket) do
        :timer.sleep(100)
        {:noreply, socket}
      end

      def handle_info(:refresh, socket) do
        task = Task.async(fn -> :ok end)
        {:noreply, assign(socket, result: Task.await(task))}
      end

      def handle_event("wait", _params, socket) when is_map(socket) do
        receive do
          {:done, result} -> {:noreply, assign(socket, result: result)}
        end
      end
    end

    defmodule MyAppWeb.WeatherComponent do
      use MyAppWeb, :live_component

      def update(assigns, socket), do: {:ok, assign(socket, Task.await_many(assigns.tasks))}
    end
    """
    |> run()
    |> assert_issues(fn issues ->
      assert issues |> Enum.map(& &1.line_no) |> Enum.sort() == [5, 10, 16, 20, 29]
    end)
  end

  test "flags configured client modules" do
    """
    defmodule MyAppWeb.WeatherLive do
      use MyAppWeb, :live_view

      def mount(_params, _session, socket), do: {:ok, assign(socket, w: MyApp.Weather.fetch())}
    end
    """
    |> run(modules: ["MyApp.Weather"])
    |> assert_issue(fn issue -> assert issue.trigger == "MyApp.Weather.fetch" end)
  end

  test "does not flag async work, polling receives, other callbacks, or other modules" do
    """
    defmodule MyAppWeb.WeatherLive do
      use MyAppWeb, :live_view

      def mount(_params, _session, socket) do
        {:ok, assign_async(socket, :weather, fn -> {:ok, %{weather: Req.get!("/w").body}} end)}
      end

      def handle_event("refresh", _params, socket) do
        {:noreply, start_async(socket, :weather, fn -> Req.get!("/w") end)}
      end

      def handle_info(:tick, socket) do
        receive do
          :stop -> {:noreply, socket}
        after
          0 -> {:noreply, socket}
        end
      end

      def handle_async(:weather, {:ok, response}, socket), do: {:noreply, assign(socket, w: response)}

      def handle_info(:supervised, socket) do
        Task.Supervisor.async_nolink(MyApp.TaskSupervisor, fn -> Req.get!("/w") end)
        {:noreply, socket}
      end

      def url, do: "/w"
      defp fetch, do: Req.get!("/w")
    end

    defmodule MyAppWeb.EmptyLive do
      use Phoenix.LiveView
    end

    defmodule MyApp.Poller do
      use GenServer

      def handle_info(:poll, state) do
        Process.sleep(1_000)
        {:noreply, state}
      end
    end
    """
    |> run()
    |> refute_issues()
  end
end
