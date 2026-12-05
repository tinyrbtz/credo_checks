defmodule Rbtz.CredoChecks.Warning.UnhandledAsyncResultTest do
  use Credo.Test.Case, async: true

  alias Rbtz.CredoChecks.Warning.UnhandledAsyncResult

  test "exposes metadata from `use Credo.Check`" do
    assert UnhandledAsyncResult.id() |> is_binary()
    assert UnhandledAsyncResult.category() |> is_atom()
    assert UnhandledAsyncResult.base_priority() |> is_atom()
    assert UnhandledAsyncResult.explanations()[:check] |> is_binary()
    assert UnhandledAsyncResult.param_defaults() |> is_list()
    assert UnhandledAsyncResult.param_names() |> is_list()
  end

  defp run(source) do
    source
    |> to_source_file()
    |> run_check(UnhandledAsyncResult)
  end

  test "flags `start_async/3` without a matching `handle_async/3`" do
    """
    defmodule MyAppWeb.WeatherLive do
      use MyAppWeb, :live_view

      def mount(_params, _session, socket) do
        {:ok, start_async(socket, :forecast, fn -> :sunny end)}
      end

      def handle_async(:weather, {:ok, weather}, socket), do: {:noreply, assign(socket, w: weather)}
    end
    """
    |> run()
    |> assert_issue(fn issue ->
      assert issue.line_no == 5
      assert issue.trigger == "start_async"
      assert issue.message =~ "`handle_async(:forecast, ...)`"
    end)
  end

  test "flags piped and qualified calls in a module without `handle_async/3`" do
    """
    defmodule MyAppWeb.WeatherLive do
      use MyAppWeb, :live_view

      def handle_event("refresh", _params, socket) do
        socket = socket |> start_async(:forecast, fn -> :sunny end)
        {:noreply, Phoenix.LiveView.start_async(socket, :radar, fn -> :clear end, supervisor: Sup)}
      end
    end
    """
    |> run()
    |> assert_issues(fn issues ->
      assert issues |> Enum.map(& &1.line_no) |> Enum.sort() == [5, 6]
    end)
  end

  test "does not flag handled names, catch-all clauses, or dynamic names" do
    """
    defmodule MyAppWeb.WeatherLive do
      use MyAppWeb, :live_view

      def mount(_params, _session, socket) do
        socket = start_async(socket, :forecast, fn -> :sunny end)
        {:ok, start_async(socket, {:city, 1}, fn -> :rain end)}
      end

      def handle_async(:forecast, {:ok, weather}, socket) when is_atom(weather),
        do: {:noreply, assign(socket, w: weather)}

      def handle_async(:forecast, {:exit, _reason}, socket), do: {:noreply, socket}
    end

    defmodule MyAppWeb.RadarLive do
      use MyAppWeb, :live_view

      def mount(_params, _session, socket), do: {:ok, start_async(socket, :radar, fn -> :clear end)}

      def handle_async(name, result, socket), do: {:noreply, assign(socket, name, result)}
    end

    defmodule MyAppWeb.EmptyLive do
      use MyAppWeb, :live_view
    end
    """
    |> run()
    |> refute_issues()
  end
end
