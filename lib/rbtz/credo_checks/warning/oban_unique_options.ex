defmodule Rbtz.CredoChecks.Warning.ObanUniqueOptions do
  use Credo.Check,
    id: "RBTZ0062",
    base_priority: :high,
    category: :warning,
    explanations: [
      check: """
      Requires Oban workers that set `unique:` to state the dedupe period,
      and to pair `period: :infinity` with `states: :incomplete`.

      Oban's defaults make uniqueness surprising: without `period:` the
      window is 60 seconds, so a duplicate enqueued a minute later runs
      anyway. With `period: :infinity`, the default states include
      `:completed`, so the same args can never run again once a job
      finishes; `states: :incomplete` dedupes only the jobs that haven't
      finished yet. A finite period with the default states is a valid
      "at most once per window" throttle and is left alone.

      Without `keys:`, Oban compares the full args, so the job's identity
      is implicit: add an arg that isn't part of it later (a timestamp, a
      `force` flag) and duplicates slip through without any error. When
      the worker reads its args, `keys:` must name the identity fields.
      Workers that ignore their args don't need it.

      The check fires on `use Oban.Worker` / `use Oban.Pro.Worker` when
      `unique:` is `true` or a literal keyword list without `period:`, or
      with `period: :infinity` but not `states: :incomplete`, or without
      `keys:` while `perform/1` (`process/1` for Pro workers) reads the
      job's args. A computed value (a variable, module attribute, or
      function call) is left alone.

      # Bad

          use Oban.Worker, unique: [keys: [:user_id]]

          use Oban.Worker, unique: [keys: [:user_id], period: :infinity]

          use Oban.Worker, unique: [period: {1, :day}]

          def perform(%Oban.Job{args: %{"user_id" => user_id}}), do: ...

      # Good

          use Oban.Worker,
            unique: [
              keys: [:user_id],
              period: :infinity,
              states: :incomplete
            ]

          use Oban.Worker, unique: [keys: [:user_id], period: {1, :day}]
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

  defp walk({:defmodule, _, [_name, [do: body]]} = ast, ctx) do
    statements = module_statements(body)

    ctx =
      for {:use, meta, [{:__aliases__, _, worker}, opts]} <- statements,
          worker in @workers and is_list(opts),
          option <- missing_options(Keyword.get(opts, :unique), reads_args?(statements)),
          reduce: ctx do
        ctx -> put_issue(ctx, issue_for(ctx, option, meta))
      end

    {ast, ctx}
  end

  defp walk(ast, ctx), do: {ast, ctx}

  defp module_statements({:__block__, _, statements}), do: statements
  defp module_statements(statement), do: [statement]

  defp missing_options(true, reads_args?), do: ["period: ..."] ++ keys_option(reads_args?)

  defp missing_options(unique, reads_args?) when is_list(unique) do
    period_options(unique) ++
      if Keyword.has_key?(unique, :keys), do: [], else: keys_option(reads_args?)
  end

  defp missing_options(_computed, _reads_args?), do: []

  defp period_options(unique) do
    case Keyword.fetch(unique, :period) do
      :error ->
        ["period: ..."]

      {:ok, :infinity} ->
        if Keyword.get(unique, :states) == :incomplete, do: [], else: ["states: :incomplete"]

      {:ok, _period} ->
        []
    end
  end

  defp keys_option(true), do: ["keys: [...]"]
  defp keys_option(false), do: []

  defp reads_args?(statements) do
    Enum.any?(statements, fn
      {:def, _, [head, body]} -> callback_reads_args?(head, body)
      _ -> false
    end)
  end

  defp callback_reads_args?({:when, _, [head, guard]}, body),
    do: callback_reads_args?(head, [guard, body])

  defp callback_reads_args?({name, _, [pattern]}, body) when name in [:perform, :process],
    do: matches_args?(pattern) or accesses_args?(body)

  defp callback_reads_args?(_head, _body), do: false

  defp matches_args?(pattern) do
    {_, found} =
      Macro.prewalk(pattern, false, fn
        {:%{}, _, fields} = node, found when is_list(fields) ->
          {node, found or Enum.any?(fields, &args_field?/1)}

        node, found ->
          {node, found}
      end)

    found
  end

  defp args_field?({:args, {:%{}, _, []}}), do: false

  defp args_field?({:args, {name, _, ctx}}) when is_atom(name) and is_atom(ctx),
    do: not ignored?(name)

  defp args_field?({:args, _pattern}), do: true
  defp args_field?(_field), do: false

  defp ignored?(name), do: name |> Atom.to_string() |> String.starts_with?("_")

  defp accesses_args?(body) do
    {_, found} =
      Macro.prewalk(body, false, fn
        {{:., _, [_, :args]}, _, []} = node, _found -> {node, true}
        node, found -> {node, found}
      end)

    found
  end

  defp issue_for(ctx, option, meta) do
    format_issue(ctx,
      message: "Add `#{option}` to the worker's `unique:` options — " <> reason(option),
      trigger: "unique",
      line_no: meta[:line]
    )
  end

  defp reason("period: ..."),
    do:
      "without it Oban dedupes for only 60 seconds (use `:infinity` to dedupe until the job runs)."

  defp reason("keys: [...]"),
    do:
      "without it Oban compares the full args, so an arg that isn't part of the job's identity lets duplicates through."

  defp reason("states: :incomplete"),
    do: "with `period: :infinity`, the default states block re-enqueueing after a job completes."
end
