defmodule Rbtz.CredoChecks.Warning.ObanWorkerWithoutQueue do
  use Credo.Check,
    id: "RBTZ0069",
    base_priority: :high,
    category: :warning,
    explanations: [
      check: """
      Requires `use Oban.Worker` / `use Oban.Pro.Worker` to name its queue.

      A worker without `queue:` enqueues into `:default`. If the app's Oban
      config doesn't start a `default` queue, those jobs are inserted and
      then sit `available` forever: nothing errors, nothing retries, and
      the work silently never happens. Naming the queue makes the choice
      explicit and easy to check against the config.

      Computed options (a module attribute or a function call) are left
      alone.

      # Bad

          use Oban.Worker, max_attempts: 3

      # Good

          use Oban.Worker, queue: :mailers, max_attempts: 3
      """
    ]

  @workers [[:Oban, :Worker], [:Oban, :Pro, :Worker]]

  @doc false
  @impl Credo.Check
  def run(%SourceFile{} = source_file, params) do
    ctx = Context.build(source_file, params, __MODULE__)
    result = Credo.Code.prewalk(source_file, &walk/2, ctx)
    result.issues
  end

  defp walk({:use, meta, [{:__aliases__, _, worker} | opts]} = ast, ctx)
       when worker in @workers do
    if missing_queue?(opts),
      do: {ast, put_issue(ctx, issue_for(ctx, meta))},
      else: {ast, ctx}
  end

  defp walk(ast, ctx), do: {ast, ctx}

  defp missing_queue?([]), do: true
  defp missing_queue?([opts]) when is_list(opts), do: not Keyword.has_key?(opts, :queue)
  defp missing_queue?(_computed), do: false

  defp issue_for(ctx, meta) do
    format_issue(ctx,
      message:
        "Add `queue:` to the worker — without it jobs go to `:default`, " <>
          "and if that queue isn't started they never run.",
      trigger: "use",
      line_no: meta[:line]
    )
  end
end
