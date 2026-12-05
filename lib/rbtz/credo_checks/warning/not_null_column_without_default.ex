defmodule Rbtz.CredoChecks.Warning.NotNullColumnWithoutDefault do
  use Credo.Check,
    id: "RBTZ0072",
    base_priority: :high,
    category: :warning,
    explanations: [
      check: """
      Forbids adding a `NOT NULL` column without a default to an existing
      table in an Ecto migration.

      Postgres can't fill the new column for rows that already exist, so
      the migration fails on any table that has data. It passes in tests
      and on a fresh dev database, where the table is empty, and then
      fails during the production deploy. `timestamps()` counts: its
      columns are `NOT NULL` by default.

      Give the column a `default:`, or add it nullable, backfill it, and
      set `null: false` with `modify` in a later step. Tables created in
      the same migration are empty, so their `alter` blocks are left
      alone, and so is `modify`.

      # Bad

          alter table(:users) do
            add :role, :text, null: false
          end

      # Good

          alter table(:users) do
            add :role, :text, null: false, default: "member"
          end
      """
    ]

  alias Rbtz.CredoChecks.MigrationSource

  @adds [:add, :add_if_not_exists]
  @creates [:create, :create_if_not_exists]

  @doc false
  @impl Credo.Check
  def run(%SourceFile{} = source_file, params) do
    if MigrationSource.migration_file?(source_file.filename) do
      ctx = Context.build(source_file, params, __MODULE__)
      ast = SourceFile.ast(source_file)
      created = created_tables(ast)

      {_ast, ctx} = Macro.prewalk(ast, ctx, &walk(&1, &2, created))
      ctx.issues
    else
      []
    end
  end

  defp walk({:alter, _, [{:table, _, [name | _]}, [do: body]]} = ast, ctx, created) do
    if table_key(name) in created,
      do: {ast, ctx},
      else: {ast, body |> statements() |> Enum.reduce(ctx, &check_column/2)}
  end

  defp walk(ast, ctx, _created), do: {ast, ctx}

  defp created_tables(ast) do
    {_ast, created} =
      Macro.prewalk(ast, [], fn
        {op, _, [{:table, _, [name | _]} | _]} = node, created when op in @creates ->
          {node, [table_key(name) | created]}

        node, created ->
          {node, created}
      end)

    created
  end

  defp table_key(name) when is_atom(name), do: Atom.to_string(name)
  defp table_key(name), do: name

  defp statements({:__block__, _, statements}), do: statements
  defp statements(statement), do: [statement]

  defp check_column(statement, ctx) do
    case column(statement) do
      {meta, op, label, opts, null_default} ->
        if Keyword.get(opts, :null, null_default) == false and
             not Keyword.has_key?(opts, :default),
           do: put_issue(ctx, issue_for(ctx, meta, op, label)),
           else: ctx

      nil ->
        ctx
    end
  end

  defp column({op, meta, [field, _type, opts]}) when op in @adds and is_list(opts),
    do: {meta, op, "`#{inspect(field)}`", opts, true}

  defp column({:timestamps, meta, []}), do: {meta, :timestamps, "`timestamps()`", [], false}

  defp column({:timestamps, meta, [opts]}) when is_list(opts),
    do: {meta, :timestamps, "`timestamps()`", opts, false}

  defp column(_statement), do: nil

  defp issue_for(ctx, meta, op, label) do
    format_issue(ctx,
      message:
        "#{label} is added `NOT NULL` without a default, so the migration fails on a table " <>
          "with rows. Add a `default:`, or add it nullable, backfill, then `modify` it to `null: false`.",
      trigger: Atom.to_string(op),
      line_no: meta[:line]
    )
  end
end
