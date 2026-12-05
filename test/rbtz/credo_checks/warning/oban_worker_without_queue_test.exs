defmodule Rbtz.CredoChecks.Warning.ObanWorkerWithoutQueueTest do
  use Credo.Test.Case, async: true

  alias Rbtz.CredoChecks.Warning.ObanWorkerWithoutQueue

  test "exposes metadata from `use Credo.Check`" do
    assert ObanWorkerWithoutQueue.id() |> is_binary()
    assert ObanWorkerWithoutQueue.category() |> is_atom()
    assert ObanWorkerWithoutQueue.base_priority() |> is_atom()
    assert ObanWorkerWithoutQueue.explanations()[:check] |> is_binary()
    assert ObanWorkerWithoutQueue.param_defaults() |> is_list()
    assert ObanWorkerWithoutQueue.param_names() |> is_list()
  end

  defp run(source) do
    source
    |> to_source_file()
    |> run_check(ObanWorkerWithoutQueue)
  end

  test "flags `use Oban.Worker` without options" do
    """
    defmodule MyApp.SyncWorker do
      use Oban.Worker

      def perform(_job), do: :ok
    end
    """
    |> run()
    |> assert_issue(fn issue ->
      assert issue.line_no == 2
      assert issue.trigger == "use"
      assert issue.message =~ "`queue:`"
    end)
  end

  test "flags options without `queue:`" do
    """
    defmodule MyApp.SyncWorker do
      use Oban.Worker, max_attempts: 3, unique: [period: 60]
    end
    """
    |> run()
    |> assert_issue(fn issue -> assert issue.line_no == 2 end)
  end

  test "flags `use Oban.Pro.Worker` without `queue:`" do
    """
    defmodule MyApp.SyncWorker do
      use Oban.Pro.Worker, max_attempts: 3
    end
    """
    |> run()
    |> assert_issue()
  end

  test "does not flag workers with `queue:`, computed options, or other `use`s" do
    """
    defmodule MyApp.MailWorker do
      use Oban.Worker, queue: :mailers
    end

    defmodule MyApp.SyncWorker do
      use Oban.Pro.Worker,
        max_attempts: 3,
        queue: :sync
    end

    defmodule MyApp.ImportWorker do
      use Oban.Worker, @worker_opts
    end

    defmodule MyApp.Server do
      use GenServer
    end
    """
    |> run()
    |> refute_issues()
  end
end
