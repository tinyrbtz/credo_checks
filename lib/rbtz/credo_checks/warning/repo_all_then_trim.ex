defmodule Rbtz.CredoChecks.Warning.RepoAllThenTrim do
  use Credo.Check,
    id: "RBTZ0081",
    base_priority: :normal,
    category: :warning,
    explanations: [
      check: """
      Forbids loading every row with `Repo.all` only to count it, check
      it for emptiness, or pick a few rows from it in Elixir.

      The database sends every matching row, Ecto builds a struct for
      each, and the code keeps a number or a handful of them. It's fast
      with test data and slows down, then runs out of memory, as the
      table grows. Ask the database instead:

      - `Enum.count/1`, `length/1`, `Enum.sum/1`, `Enum.min/1`,
        `Enum.max/1` → `Repo.aggregate`
      - `Enum.empty?/1`, `Enum.any?/1` → `Repo.exists?`
      - `hd/1`, `List.first/1`, `List.last/1`, `Enum.at/2`,
        `Enum.take/2` → `order_by` + `limit`

      Only the call directly after `Repo.all` is checked, and only in
      `.ex` files. Calls with a callback (`Enum.filter/2`,
      `Enum.sort_by/2`, `Enum.count/2`) are left alone: their logic often
      can't run in SQL.

      # Bad

          query |> Repo.all() |> length()

          query |> Repo.all() |> Enum.empty?()

      # Good

          Repo.aggregate(query, :count)

          not Repo.exists?(query)
      """
    ]

  @enum_reductions [count: 1, empty?: 1, any?: 1, sum: 1, min: 1, max: 1, at: 2, take: 2]

  @doc false
  @impl Credo.Check
  def run(%SourceFile{} = source_file, params) do
    if String.ends_with?(source_file.filename, ".ex") do
      ctx = Context.build(source_file, params, __MODULE__)
      result = Credo.Code.prewalk(source_file, &walk/2, ctx)
      result.issues
    else
      []
    end
  end

  defp walk({:|>, _, [subject, {call, meta, args}]} = ast, ctx) when is_list(args),
    do: {ast, check({call, meta, [subject | args]}, ctx)}

  defp walk({_, _, [_ | _]} = ast, ctx), do: {ast, check(ast, ctx)}
  defp walk(ast, ctx), do: {ast, ctx}

  defp check({_, meta, [subject | _]} = call, ctx) do
    case reduction(call) do
      {:ok, name} ->
        if repo_all?(subject), do: put_issue(ctx, issue_for(ctx, name, meta)), else: ctx

      :error ->
        ctx
    end
  end

  defp reduction({{:., _, [{:__aliases__, _, [:Enum]}, fun]}, _, args}) do
    if {fun, length(args)} in @enum_reductions, do: {:ok, "Enum.#{fun}"}, else: :error
  end

  defp reduction({{:., _, [{:__aliases__, _, [:List]}, fun]}, _, [_]})
       when fun in [:first, :last],
       do: {:ok, "List.#{fun}"}

  defp reduction({fun, _, [_]}) when fun in [:hd, :length], do: {:ok, "#{fun}"}
  defp reduction(_call), do: :error

  defp repo_all?({:|>, _, [_query, call]}), do: repo_all?(call)

  defp repo_all?({{:., _, [{:__aliases__, _, parts}, :all]}, _, _}),
    do: List.last(parts) == :Repo

  defp repo_all?(_ast), do: false

  defp issue_for(ctx, name, meta) do
    format_issue(ctx,
      message:
        "Ask the database instead of `#{name}` after `Repo.all` — loading every row to " <>
          "reduce it in memory gets slower as the table grows (`Repo.aggregate`, " <>
          "`Repo.exists?`, `limit`).",
      trigger: "Repo.all",
      line_no: meta[:line]
    )
  end
end
