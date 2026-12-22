defmodule Rbtz.CredoChecks.Warning.TaskAsyncStreamWithoutOnTimeoutTest do
  use Credo.Test.Case, async: true

  alias Rbtz.CredoChecks.Warning.TaskAsyncStreamWithoutOnTimeout

  test "exposes metadata from `use Credo.Check`" do
    assert TaskAsyncStreamWithoutOnTimeout.id() |> is_binary()
    assert TaskAsyncStreamWithoutOnTimeout.category() == :warning
    assert TaskAsyncStreamWithoutOnTimeout.base_priority() == :high
    assert TaskAsyncStreamWithoutOnTimeout.explanations()[:check] |> is_binary()
    assert TaskAsyncStreamWithoutOnTimeout.param_defaults() |> is_list()
    assert TaskAsyncStreamWithoutOnTimeout.param_names() |> is_list()
  end

  test "flags Task.async_stream calls missing on_timeout: :kill_task" do
    """
    defmodule Sample do
      def run(items) do
        a = Task.async_stream(items, &String.upcase/1)
        b = items |> Task.async_stream(&String.upcase/1, max_concurrency: 4)
        c = Task.async_stream(items, String, :upcase, [])
        d = Task.async_stream(items, &String.upcase/1, on_timeout: :exit)
        {a, b, c, d}
      end
    end
    """
    |> to_source_file()
    |> run_check(TaskAsyncStreamWithoutOnTimeout)
    |> assert_issues(fn issues ->
      assert Enum.map(issues, &{&1.trigger, &1.line_no}) == [
               {"Task.async_stream", 3},
               {"Task.async_stream", 4},
               {"Task.async_stream", 5},
               {"Task.async_stream", 6}
             ]
    end)
  end

  test "flags Task.Supervisor.async_stream and async_stream_nolink without on_timeout: :kill_task" do
    """
    defmodule Sample do
      def run(sup, items) do
        a = Task.Supervisor.async_stream(sup, items, &String.upcase/1)
        b = Task.Supervisor.async_stream_nolink(sup, items, &String.upcase/1, timeout: 5_000)
        {a, b}
      end
    end
    """
    |> to_source_file()
    |> run_check(TaskAsyncStreamWithoutOnTimeout)
    |> assert_issues(fn issues ->
      assert Enum.map(issues, &{&1.trigger, &1.line_no}) == [
               {"Task.Supervisor.async_stream", 3},
               {"Task.Supervisor.async_stream_nolink", 4}
             ]
    end)
  end

  test "allows on_timeout: :kill_task, timeout: :infinity, dynamic opts, and unrelated arities" do
    """
    defmodule Sample do
      def run(sup, items, opts) do
        a = Task.async_stream(items, &String.upcase/1, on_timeout: :kill_task)
        b = items |> Task.async_stream(&String.upcase/1, timeout: :infinity)
        c = Task.async_stream(items, &String.upcase/1, opts)
        d = Task.Supervisor.async_stream_nolink(sup, items, &String.upcase/1, on_timeout: :kill_task)
        e = Task.async_stream(items)
        {a, b, c, d, e}
      end
    end
    """
    |> to_source_file()
    |> run_check(TaskAsyncStreamWithoutOnTimeout)
    |> refute_issues()
  end
end
