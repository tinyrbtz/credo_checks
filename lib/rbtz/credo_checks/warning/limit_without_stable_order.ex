defmodule Rbtz.CredoChecks.Warning.LimitWithoutStableOrder do
  use Credo.Check,
    id: "RBTZ0083",
    base_priority: :normal,
    category: :warning,
    param_defaults: [unique_fields: [:id]],
    explanations: [
      check: """
      Requires an Ecto query with `limit` to order by a unique column.

      Without `order_by`, SQL returns rows in whatever order the plan
      produces, and that changes with table size, vacuum and index
      choice: the same "latest 10" can return different rows, and pages
      repeat or skip rows. An `order_by` on a column that can tie (a
      timestamp, a score) has the same problem among the tied rows. End
      the order with a unique column such as `id`.

      Queries whose base is a variable or a function call are skipped,
      since the order may be set elsewhere, and so are dynamic orders
      (`^order`, `fragment(...)`). `limit(1)` without any `order_by` is
      allowed, for "any matching row" lookups. A `distinct(true)` query
      that orders by every field it selects is stable already: its rows
      can't tie. So is a `group_by` query that orders by every field it
      groups by.

      # Bad

          Post |> order_by(desc: :inserted_at) |> limit(10)

      # Good

          Post |> order_by(desc: :inserted_at, desc: :id) |> limit(10)
      """,
      params: [
        unique_fields: "Columns that make an order unique when they appear in `order_by`."
      ]
    ]

  @stages [:limit, :order_by, :distinct, :select, :group_by]

  @doc false
  @impl Credo.Check
  def run(%SourceFile{} = source_file, params) do
    ctx = Context.build(source_file, params, __MODULE__)
    unique = Params.get(params, :unique_fields, __MODULE__)
    result = Credo.Code.prewalk(source_file, &walk(&1, &2, unique), ctx)
    result.issues
  end

  defp walk({:|>, _, _} = ast, ctx, unique) do
    [base | calls] = flatten(ast)
    stages = calls |> Enum.map(&stage/1) |> Enum.reject(&is_nil/1)

    ctx =
      case source(base) do
        {:ok, keywords, meta} -> check(keywords, meta, stages, unique, ctx)
        :skip -> ctx
      end

    {{:__block__, [], [inner(base) | Enum.map(calls, &inner/1)]}, ctx}
  end

  defp walk({:from, meta, _} = ast, ctx, unique) do
    case source(ast) do
      {:ok, keywords, _meta} -> {ast, check(keywords, meta, [], unique, ctx)}
      :skip -> {ast, ctx}
    end
  end

  defp walk(ast, ctx, _unique), do: {ast, ctx}

  defp flatten({:|>, _, [left, right]}), do: flatten(left) ++ [right]
  defp flatten(ast), do: [ast]

  defp inner({:from, _, args}), do: args
  defp inner({_, _, args}) when is_list(args), do: args
  defp inner(ast), do: ast

  defp source({:__aliases__, meta, _}), do: {:ok, [], meta}
  defp source(table) when is_binary(table), do: {:ok, [], []}

  defp source({:from, meta, [from | rest]}) do
    if static?(from), do: {:ok, keywords(rest), meta}, else: :skip
  end

  defp source(_base), do: :skip

  defp static?({:in, _, [_binding, source]}), do: static?(source)
  defp static?({:__aliases__, _, _}), do: true
  defp static?(source), do: is_binary(source)

  defp keywords([keywords]) when is_list(keywords), do: keywords
  defp keywords(_rest), do: []

  defp stage({name, meta, args}) when name in @stages and is_list(args), do: {name, meta, args}

  defp stage({{:., _, [{:__aliases__, _, [:Ecto, :Query]}, name]}, meta, args})
       when name in @stages,
       do: {name, meta, args}

  defp stage(_call), do: nil

  defp check(keywords, meta, stages, unique, ctx) do
    limits =
      for({:limit, value} <- keywords, do: {value, meta}) ++
        for {:limit, meta, args} <- stages, do: {List.last(args), meta}

    orders =
      Keyword.get_values(keywords, :order_by) ++
        for {:order_by, _, args} <- stages, do: List.last(args)

    distinct? =
      Keyword.get(keywords, :distinct) == true or
        Enum.any?(stages, &match?({:distinct, _, [true]}, &1))

    selects =
      Keyword.get_values(keywords, :select) ++
        for {:select, _, args} <- stages, do: List.last(args)

    groups =
      Keyword.get_values(keywords, :group_by) ++
        for {:group_by, _, args} <- stages, do: List.last(args)

    stable =
      ordered_fields(groups, orders) ++
        if(distinct?, do: ordered_fields(selects, orders), else: [])

    case problem(limits, orders, unique ++ stable) do
      nil -> ctx
      problem -> put_issue(ctx, issue_for(ctx, problem, limits |> List.last() |> elem(1)))
    end
  end

  defp ordered_fields(fields_ast, orders) do
    {_ast, fields} = Macro.prewalk(fields_ast, [], &collect_field/2)

    if fields != [] and Enum.all?(fields, fn field -> contains?(orders, &(&1 == field)) end),
      do: fields,
      else: []
  end

  defp collect_field({{:., _, [{binding, _, context}, field]}, _, []} = ast, fields)
       when is_atom(binding) and is_atom(context) and is_atom(field),
       do: {ast, [field | fields]}

  defp collect_field(ast, fields), do: {ast, fields}

  defp problem([], _orders, _unique), do: nil

  defp problem(limits, [], _unique),
    do: if(Enum.all?(limits, &(elem(&1, 0) == 1)), do: nil, else: :unordered)

  defp problem(_limits, orders, unique) do
    if contains?(orders, &dynamic?/1) or contains?(orders, &(&1 in unique)),
      do: nil,
      else: :unstable
  end

  defp dynamic?({op, _, _}) when op in [:^, :fragment], do: true
  defp dynamic?(_ast), do: false

  defp contains?(ast, fun) do
    {_ast, found} = Macro.prewalk(ast, false, &{&1, &2 or fun.(&1)})
    found
  end

  defp issue_for(ctx, problem, meta) do
    format_issue(ctx,
      message: message(problem),
      trigger: "limit",
      line_no: meta[:line]
    )
  end

  defp message(:unordered),
    do:
      "`limit` without `order_by` returns arbitrary rows, which can change between calls. " <>
        "Order by a unique column such as `id`."

  defp message(:unstable),
    do:
      "`order_by` has no unique column, so tied rows come back in any order and `limit` " <>
        "cuts them inconsistently. End the order with `id`."
end
