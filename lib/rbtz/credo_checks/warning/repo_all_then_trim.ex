defmodule Rbtz.CredoChecks.Warning.RepoAllThenTrim do
  use Credo.Check,
    id: "RBTZ0081",
    base_priority: :normal,
    category: :warning,
    explanations: [
      check: """
      Forbids loading every row with `Repo.all` and then filtering,
      counting, sorting or picking from the result in Elixir.

      The database sends every matching row, Ecto builds a struct for
      each, and the code throws most of them away. It's fast with test
      data and slows down, then runs out of memory, as the table grows.
      Do the work in the query instead:

      - `Enum.filter/reject/find` → `where`
      - `Enum.count`, `length`, `Enum.sum`, `Enum.min/max` → `Repo.aggregate`
      - `Enum.empty?/any?` → `Repo.exists?`
      - `Enum.sort/sort_by/take/at`, `hd`, `List.first/last` → `order_by` + `limit`
      - `Enum.map(& &1.field)` → `select`

      Only the call directly after `Repo.all` is checked.

      # Bad

          query |> Repo.all() |> Enum.filter(& &1.active)

          query |> Repo.all() |> length()

      # Good

          query |> where([u], u.active) |> Repo.all()

          Repo.aggregate(query, :count)
      """
    ]

  @enum_trims [
    :filter,
    :reject,
    :find,
    :count,
    :sum,
    :min,
    :max,
    :min_by,
    :max_by,
    :sort,
    :sort_by,
    :take,
    :at,
    :empty?,
    :any?
  ]

  @doc false
  @impl Credo.Check
  def run(%SourceFile{} = source_file, params) do
    ctx = Context.build(source_file, params, __MODULE__)
    result = Credo.Code.prewalk(source_file, &walk/2, ctx)
    result.issues
  end

  defp walk({:|>, _, [subject, {call, meta, args}]} = ast, ctx) when is_list(args),
    do: {ast, check({call, meta, [subject | args]}, ctx)}

  defp walk({_, _, [_ | _]} = ast, ctx), do: {ast, check(ast, ctx)}
  defp walk(ast, ctx), do: {ast, ctx}

  defp check({_, meta, [subject | _]} = call, ctx) do
    case trim(call) do
      {:ok, name} ->
        if repo_all?(subject), do: put_issue(ctx, issue_for(ctx, name, meta)), else: ctx

      :error ->
        ctx
    end
  end

  defp trim({{:., _, [{:__aliases__, _, [:Enum]}, :map]}, _, [_, fun]}) do
    if field_access?(fun), do: {:ok, "Enum.map"}, else: :error
  end

  defp trim({{:., _, [{:__aliases__, _, [:Enum]}, fun]}, _, _}) when fun in @enum_trims,
    do: {:ok, "Enum.#{fun}"}

  defp trim({{:., _, [{:__aliases__, _, [:List]}, fun]}, _, [_]}) when fun in [:first, :last],
    do: {:ok, "List.#{fun}"}

  defp trim({fun, _, [_]}) when fun in [:hd, :length], do: {:ok, "#{fun}"}
  defp trim(_call), do: :error

  defp field_access?({:&, _, [{{:., _, [{:&, _, [1]}, _field]}, _, []}]}), do: true

  defp field_access?(
         {:fn, _, [{:->, _, [[{var, _, _}], {{:., _, [{var, _, _}, _field]}, _, []}]}]}
       ),
       do: true

  defp field_access?(_fun), do: false

  defp repo_all?({:|>, _, [_query, call]}), do: repo_all?(call)

  defp repo_all?({{:., _, [{:__aliases__, _, parts}, :all]}, _, _}),
    do: List.last(parts) == :Repo

  defp repo_all?(_ast), do: false

  defp issue_for(ctx, name, meta) do
    format_issue(ctx,
      message:
        "Do this in the query instead of `#{name}` after `Repo.all` — loading every row to " <>
          "trim it in memory gets slower as the table grows (`where`, `select`, `limit`, " <>
          "`Repo.aggregate`, `Repo.exists?`).",
      trigger: "Repo.all",
      line_no: meta[:line]
    )
  end
end
