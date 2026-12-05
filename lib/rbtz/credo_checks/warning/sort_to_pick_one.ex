defmodule Rbtz.CredoChecks.Warning.SortToPickOne do
  use Credo.Check,
    id: "RBTZ0075",
    base_priority: :normal,
    category: :warning,
    explanations: [
      check: """
      Forbids sorting a list only to take its first or last element.

      Sorting costs O(n log n) and builds a new list; `Enum.min/2`,
      `Enum.max/2`, `Enum.min_by/3` and `Enum.max_by/3` find the same
      element in one pass. They raise `Enum.EmptyError` on an empty list
      (like `hd/1`); pass an empty fallback, such as `fn -> nil end`, to
      get `List.first/1`'s `nil` instead.

      Flagged: `Enum.sort/1,2` or `Enum.sort_by/2,3` (optionally followed
      by `Enum.reverse/1`) whose result goes to `hd/1`, `List.first/1`,
      `List.last/1`, `Enum.at(_, 0 | -1)` or `Enum.take(_, 1 | -1)`.

      # Bad

          scores |> Enum.sort(:desc) |> hd()

          rows |> Enum.sort_by(& &1.inserted_at) |> List.first()

      # Good

          Enum.max(scores)

          Enum.min_by(rows, & &1.inserted_at, DateTime, fn -> nil end)
      """
    ]

  @doc false
  @impl Credo.Check
  def run(%SourceFile{} = source_file, params) do
    ctx = Context.build(source_file, params, __MODULE__)
    result = Credo.Code.prewalk(source_file, &walk/2, ctx)
    result.issues
  end

  defp walk({:|>, meta, [subject, pick]} = ast, ctx) do
    if pick_args(pick) == {:ok, []} and sorted?(subject),
      do: {ast, put_issue(ctx, issue_for(ctx, meta))},
      else: {ast, ctx}
  end

  defp walk({_, meta, _} = ast, ctx) do
    case pick_args(ast) do
      {:ok, [subject]} ->
        if sorted?(subject),
          do: {ast, put_issue(ctx, issue_for(ctx, meta))},
          else: {ast, ctx}

      _ ->
        {ast, ctx}
    end
  end

  defp walk(ast, ctx), do: {ast, ctx}

  defp pick_args({:hd, _, args}) when is_list(args), do: {:ok, args}

  defp pick_args({{:., _, [{:__aliases__, _, [:List]}, fun]}, _, args})
       when fun in [:first, :last],
       do: {:ok, args}

  defp pick_args({{:., _, [{:__aliases__, _, [:Enum]}, :at]}, _, args}),
    do: leading_args(args, [0, -1])

  defp pick_args({{:., _, [{:__aliases__, _, [:Enum]}, :take]}, _, args}),
    do: leading_args(args, [1, -1])

  defp pick_args(_ast), do: :error

  defp leading_args(args, indexes) do
    case Enum.split(args, -1) do
      {leading, [index]} -> if integer(index) in indexes, do: {:ok, leading}, else: :error
      {[], []} -> :error
    end
  end

  defp integer({:-, _, [int]}) when is_integer(int), do: -int
  defp integer(int), do: int

  defp sorted?({:|>, _, [list, {{:., _, [{:__aliases__, _, [:Enum]}, :reverse]}, _, []}]}),
    do: sorted?(list)

  defp sorted?({:|>, _, [_list, call]}), do: sorted?(call)

  defp sorted?({{:., _, [{:__aliases__, _, [:Enum]}, :reverse]}, _, [list]}), do: sorted?(list)

  defp sorted?({{:., _, [{:__aliases__, _, [:Enum]}, fun]}, _, _})
       when fun in [:sort, :sort_by],
       do: true

  defp sorted?(_ast), do: false

  defp issue_for(ctx, meta) do
    format_issue(ctx,
      message:
        "Use `Enum.min/max` (or `min_by/max_by`) instead of sorting to pick one element — " <>
          "one pass instead of a full sort.",
      trigger: "Enum.sort",
      line_no: meta[:line]
    )
  end
end
