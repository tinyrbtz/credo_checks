defmodule Rbtz.CredoChecks.Warning.TaskAsyncStreamWithoutOnTimeout do
  use Credo.Check,
    id: "RBTZ0098",
    base_priority: :high,
    category: :warning,
    explanations: [
      check: """
      Requires `on_timeout: :kill_task` on `Task.async_stream/2-5`,
      `Task.Supervisor.async_stream/3-6`, and
      `Task.Supervisor.async_stream_nolink/3-6`.

      By default, `async_stream` uses `on_timeout: :exit`, which exits the
      calling process (such as a LiveView or request handler) when any single
      item exceeds `:timeout` instead of returning `{:exit, :timeout}`.
      Passing `on_timeout: :kill_task` terminates the timed-out task and lets
      the caller handle `{:exit, :timeout}` cleanly.

      Calls with `timeout: :infinity` or a non-literal options expression are
      skipped.

      # Bad

          Task.async_stream(items, &process/1, max_concurrency: 4)
          items |> Task.async_stream(&process/1)

      # Good

          Task.async_stream(items, &process/1, max_concurrency: 4, on_timeout: :kill_task)
      """
    ]

  @supervisor_funs [:async_stream, :async_stream_nolink]

  @doc false
  @impl Credo.Check
  def run(%SourceFile{} = source_file, params) do
    ctx = Context.build(source_file, params, __MODULE__)
    result = Credo.Code.prewalk(source_file, &walk/2, ctx)
    Enum.sort_by(result.issues, & &1.line_no)
  end

  defp walk({:|>, meta, [lhs, {callee, call_meta, args}]}, ctx) when is_list(args) do
    ctx = check_call({callee, call_meta, [lhs | args]}, ctx)
    {{:|>, meta, [lhs, {:__block__, [], args}]}, ctx}
  end

  defp walk(ast, ctx), do: {ast, check_call(ast, ctx)}

  defp check_call({{:., _, [{:__aliases__, _, [:Task]}, :async_stream]}, meta, args}, ctx) do
    check_args(args, [2, 4], [3, 5], "Task.async_stream", meta, ctx)
  end

  defp check_call(
         {{:., _, [{:__aliases__, _, [:Task, :Supervisor]}, fun]}, meta, args},
         ctx
       )
       when fun in @supervisor_funs do
    check_args(args, [3, 5], [4, 6], "Task.Supervisor.#{fun}", meta, ctx)
  end

  defp check_call(_ast, ctx), do: ctx

  defp check_args(args, no_opts_arities, with_opts_arities, trigger, meta, ctx) do
    arity = length(args)

    cond do
      arity in no_opts_arities ->
        put_issue(ctx, issue_for(ctx, trigger, meta))

      arity in with_opts_arities ->
        check_opts(List.last(args), trigger, meta, ctx)

      true ->
        ctx
    end
  end

  defp check_opts(opts, trigger, meta, ctx) when is_list(opts) do
    if Keyword.keyword?(opts) and not safe_opts?(opts) do
      put_issue(ctx, issue_for(ctx, trigger, meta))
    else
      ctx
    end
  end

  defp check_opts(_dynamic_opts, _trigger, _meta, ctx), do: ctx

  defp safe_opts?(opts) do
    Keyword.get(opts, :on_timeout) == :kill_task or Keyword.get(opts, :timeout) == :infinity
  end

  defp issue_for(ctx, trigger, meta) do
    format_issue(ctx,
      message:
        "Pass `on_timeout: :kill_task` to `#{trigger}` so a timed-out task yields " <>
          "`{:exit, :timeout}` instead of crashing the caller.",
      trigger: trigger,
      line_no: meta[:line]
    )
  end
end
