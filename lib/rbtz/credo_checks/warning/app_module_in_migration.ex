defmodule Rbtz.CredoChecks.Warning.AppModuleInMigration do
  use Credo.Check,
    id: "RBTZ0073",
    base_priority: :high,
    category: :warning,
    param_defaults: [allowed_suffixes: ["MigrationHelpers"]],
    explanations: [
      check: """
      Forbids referencing the app's own modules (schemas, contexts,
      services) from an Ecto migration.

      A migration runs against whatever the app code looks like when it is
      deployed, not when it was written. Once the schema gains a field or
      the context function changes, an old migration that calls it breaks
      on a fresh database, or quietly does something different. Copy what
      the migration needs into it: schemaless `repo().update_all("users",
      ...)`, `execute/1` with SQL, or a private function.

      The app's namespace is the first segment of the migration module's
      name (`MyApp` in `MyApp.Repo.Migrations.AddRoles`). Modules whose
      last segment ends with one of `allowed_suffixes` are allowed, for
      helpers written to be stable across migrations.

      # Bad

          defmodule MyApp.Repo.Migrations.BackfillRoles do
            use Ecto.Migration

            def up do
              repo().update_all(MyApp.Accounts.User, set: [role: "member"])
            end
          end

      # Good

          defmodule MyApp.Repo.Migrations.BackfillRoles do
            use Ecto.Migration

            def up do
              repo().update_all("users", set: [role: "member"])
            end
          end
      """,
      params: [
        allowed_suffixes:
          "Module name suffixes (matched against the last segment) that migrations may use."
      ]
    ]

  alias Rbtz.CredoChecks.MigrationSource

  @doc false
  @impl Credo.Check
  def run(%SourceFile{} = source_file, params) do
    if MigrationSource.migration_file?(source_file.filename) do
      ctx = Context.build(source_file, params, __MODULE__)
      suffixes = Params.get(params, :allowed_suffixes, __MODULE__)

      {_ast, {ctx, _own}} =
        source_file
        |> SourceFile.ast()
        |> Macro.prewalk({ctx, nil}, &walk(&1, &2, suffixes))

      ctx.issues
    else
      []
    end
  end

  defp walk({:defmodule, _, [{:__aliases__, _, own} | _]} = ast, {ctx, nil}, _suffixes),
    do: {ast, {ctx, own}}

  defp walk({:__aliases__, meta, [app | _] = parts} = ast, {ctx, [app | _] = own}, suffixes)
       when parts != own do
    if allowed?(parts, suffixes),
      do: {ast, {ctx, own}},
      else: {ast, {put_issue(ctx, issue_for(ctx, parts, meta)), own}}
  end

  defp walk(ast, acc, _suffixes), do: {ast, acc}

  defp allowed?(parts, suffixes) do
    last = parts |> List.last() |> Atom.to_string()
    Enum.any?(suffixes, &String.ends_with?(last, &1))
  end

  defp issue_for(ctx, parts, meta) do
    name = Enum.map_join(parts, ".", &Atom.to_string/1)

    format_issue(ctx,
      message:
        "Don't use `#{name}` in a migration — it runs the app code as deployed, so later " <>
          "changes break or alter this migration. Copy what it needs into the migration.",
      trigger: name,
      line_no: meta[:line]
    )
  end
end
