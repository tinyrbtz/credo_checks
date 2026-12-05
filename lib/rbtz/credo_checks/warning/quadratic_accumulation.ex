defmodule Rbtz.CredoChecks.Warning.QuadraticAccumulation do
  use Credo.Check,
    id: "RBTZ0080",
    base_priority: :normal,
    category: :warning,
    explanations: [
      check: """
      Forbids appending to an accumulator with `++` inside a loop.

      `left ++ right` copies all of `left`. With the accumulator on the
      left, every iteration copies everything collected so far, so
      building a list of n items this way takes O(n²) time. Prepend
      instead (`[item | acc]`) and call `Enum.reverse/1` once at the end,
      or build the list with `Enum.map/2`, `Enum.flat_map/2` or `for`.

      The check looks at the accumulator of `Enum.reduce/3`,
      `Enum.reduce_while/3`, `Enum.map_reduce/3`,
      `Enum.flat_map_reduce/3` and `Enum.scan/3` callbacks, of
      `for ... reduce:`, and at the arguments of functions that call
      themselves. Appending to a binary with `<>` is fine: the BEAM grows
      the accumulator in place.

      # Bad

          Enum.reduce(rows, [], fn row, acc -> acc ++ [String.trim(row)] end)

      # Good

          rows |> Enum.reduce([], fn row, acc -> [String.trim(row) | acc] end) |> Enum.reverse()

          Enum.map(rows, &String.trim/1)
      """
    ]

  @reducers [:reduce, :reduce_while, :map_reduce, :flat_map_reduce, :scan]

  @doc false
  @impl Credo.Check
  def run(%SourceFile{} = source_file, params) do
    ctx = Context.build(source_file, params, __MODULE__)
    result = Credo.Code.prewalk(source_file, &walk/2, ctx)
    Enum.uniq_by(result.issues, &{&1.line_no, &1.column})
  end

  defp walk({{:., _, [{:__aliases__, _, [:Enum]}, fun]}, _, args} = ast, ctx)
       when fun in @reducers and is_list(args) do
    ctx =
      for {:fn, _, clauses} <- args,
          {:->, _, [params, body]} <- clauses,
          reduce: ctx,
          do: (ctx -> check_appends(body, params |> unguarded() |> List.last() |> vars(), ctx))

    {ast, ctx}
  end

  defp walk({:for, _, args} = ast, ctx) when is_list(args) do
    options = Enum.filter(args, &Keyword.keyword?/1)

    ctx =
      for opts <- options,
          Keyword.has_key?(opts, :reduce),
          opts <- options,
          {:->, _, [[acc], body]} <- List.wrap(opts[:do]),
          reduce: ctx,
          do: (ctx -> check_appends(body, vars(acc), ctx))

    {ast, ctx}
  end

  defp walk({def, _, [head, body]} = ast, ctx) when def in [:def, :defp] do
    case unguarded([head]) do
      [{name, _, params}] when is_atom(name) and is_list(params) ->
        recursive = body |> recursive_args(name, length(params)) |> vars()
        threaded = params |> vars() |> MapSet.intersection(recursive)

        {ast, check_appends(body, threaded, ctx)}

      _ ->
        {ast, ctx}
    end
  end

  defp walk(ast, ctx), do: {ast, ctx}

  defp unguarded([{:when, _, args}]), do: Enum.drop(args, -1)
  defp unguarded(params), do: params

  defp recursive_args(body, name, arity) do
    {_body, args} =
      Macro.prewalk(body, [], fn
        {^name, _, args} = node, acc when is_list(args) and length(args) == arity ->
          {node, [args | acc]}

        node, acc ->
          {node, acc}
      end)

    args
  end

  defp check_appends(body, acc_vars, ctx) do
    {_body, ctx} =
      Macro.prewalk(body, ctx, fn
        {:++, meta, [left, _right]} = node, ctx ->
          if accumulator?(left, acc_vars),
            do: {node, put_issue(ctx, issue_for(ctx, meta))},
            else: {node, ctx}

        node, ctx ->
          {node, ctx}
      end)

    ctx
  end

  defp vars(pattern) do
    {_pattern, vars} =
      Macro.prewalk(pattern, MapSet.new(), fn
        {name, _, context} = node, vars when is_atom(name) and is_atom(context) ->
          if String.starts_with?(Atom.to_string(name), "_"),
            do: {node, vars},
            else: {node, MapSet.put(vars, name)}

        node, vars ->
          {node, vars}
      end)

    vars
  end

  defp accumulator?({name, _, context}, vars) when is_atom(context), do: name in vars
  defp accumulator?({{:., _, [inner, _field]}, _, []}, vars), do: accumulator?(inner, vars)
  defp accumulator?(_expr, _vars), do: false

  defp issue_for(ctx, meta) do
    format_issue(ctx,
      message:
        "Appending to the accumulator with `++` copies it on every iteration (quadratic). " <>
          "Prepend with `[item | acc]` and call `Enum.reverse/1` once, or use `Enum.map/2` or `for`.",
      trigger: "++",
      line_no: meta[:line],
      column: meta[:column]
    )
  end
end
