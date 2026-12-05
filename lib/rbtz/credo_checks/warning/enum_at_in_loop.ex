defmodule Rbtz.CredoChecks.Warning.EnumAtInLoop do
  use Credo.Check,
    id: "RBTZ0079",
    base_priority: :normal,
    category: :warning,
    explanations: [
      check: """
      Forbids indexing a list by a loop variable with `Enum.at/2`,
      `Enum.fetch/2` or `Enum.fetch!/2`.

      Lists are linked lists: `Enum.at(list, i)` walks `i` elements from
      the head every time. Called once per iteration with the loop's index
      it turns a linear pass into a quadratic one, which is invisible with
      ten test rows and slow with ten thousand real ones.

      Walk the list alongside the loop instead (`Enum.zip/2`,
      `Enum.with_index/2`), or convert it once to a tuple (`elem/2`) or a
      map for constant-time access.

      The check fires inside `for` comprehensions and `fn`/`&` callbacks
      passed to `Enum` or `Stream` when the index comes from the loop and
      the list doesn't. Fixed indexes (`Enum.at(row, 2)`) and lists that
      are the loop's own elements are left alone.

      # Bad

          for i <- 0..(length(names) - 1), do: {Enum.at(names, i), Enum.at(scores, i)}

      # Good

          Enum.zip(names, scores)
      """
    ]

  @indexers [:at, :fetch, :fetch!]
  @loop_modules [:Enum, :Stream]

  @doc false
  @impl Credo.Check
  def run(%SourceFile{} = source_file, params) do
    ctx = Context.build(source_file, params, __MODULE__)
    result = source_file |> SourceFile.ast() |> scan(MapSet.new(), ctx)
    result.issues
  end

  defp scan({:for, _, args}, bound, ctx) when is_list(args) do
    scan(args, MapSet.union(bound, generator_vars(args)), ctx)
  end

  defp scan(
         {:|>, _, [subject, {{:., _, [{:__aliases__, _, [mod]}, _]} = call, meta, args}]},
         bound,
         ctx
       )
       when mod in @loop_modules and is_list(args),
       do: scan({call, meta, [subject | args]}, bound, ctx)

  defp scan({{:., _, [{:__aliases__, _, [mod]}, fun]}, meta, args}, bound, ctx)
       when mod in @loop_modules and is_list(args) do
    ctx =
      if mod == :Enum and fun in @indexers,
        do: check_index(args, fun, meta, bound, ctx),
        else: ctx

    Enum.reduce(args, ctx, &scan_callback(&1, bound, &2))
  end

  defp scan({form, _, args}, bound, ctx), do: scan(args, bound, scan(form, bound, ctx))
  defp scan({left, right}, bound, ctx), do: scan(right, bound, scan(left, bound, ctx))
  defp scan(list, bound, ctx) when is_list(list), do: Enum.reduce(list, ctx, &scan(&1, bound, &2))
  defp scan(_leaf, _bound, ctx), do: ctx

  defp scan_callback({:fn, _, clauses}, bound, ctx) do
    Enum.reduce(clauses, ctx, fn {:->, _, [params, body]}, ctx ->
      scan(body, MapSet.union(bound, vars(params)), ctx)
    end)
  end

  defp scan_callback({:&, _, [body]}, bound, ctx) when not is_integer(body),
    do: scan(body, MapSet.put(bound, :&), ctx)

  defp scan_callback(arg, bound, ctx), do: scan(arg, bound, ctx)

  defp check_index([list, index | _], fun, meta, bound, ctx) do
    if refs?(index, bound) and not refs?(list, bound),
      do: put_issue(ctx, issue_for(ctx, fun, meta)),
      else: ctx
  end

  defp check_index(_args, _fun, _meta, _bound, ctx), do: ctx

  defp generator_vars(args) do
    for {:<-, _, [pattern, _enum]} <- args, var <- vars(pattern), into: MapSet.new(), do: var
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

  defp refs?(expr, bound) do
    {_expr, found} =
      Macro.prewalk(expr, false, fn
        {:&, _, [n]} = node, found when is_integer(n) -> {node, found or :& in bound}
        {name, _, context} = node, found when is_atom(context) -> {node, found or name in bound}
        node, found -> {node, found}
      end)

    found
  end

  defp issue_for(ctx, fun, meta) do
    format_issue(ctx,
      message:
        "`Enum.#{fun}` walks the list from its head on every iteration, so this loop is " <>
          "quadratic. Walk the lists together (`Enum.zip/2`, `Enum.with_index/2`) or index a tuple.",
      trigger: "Enum.#{fun}",
      line_no: meta[:line]
    )
  end
end
