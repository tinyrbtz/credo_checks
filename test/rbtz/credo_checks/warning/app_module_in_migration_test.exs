defmodule Rbtz.CredoChecks.Warning.AppModuleInMigrationTest do
  use Credo.Test.Case, async: true

  alias Rbtz.CredoChecks.Warning.AppModuleInMigration

  @migration "priv/repo/migrations/20260101000000_backfill_roles.exs"

  test "exposes metadata from `use Credo.Check`" do
    assert AppModuleInMigration.id() |> is_binary()
    assert AppModuleInMigration.category() |> is_atom()
    assert AppModuleInMigration.base_priority() |> is_atom()
    assert AppModuleInMigration.explanations()[:check] |> is_binary()
    assert AppModuleInMigration.param_defaults() |> is_list()
    assert AppModuleInMigration.param_names() |> is_list()
  end

  defp run(source, params \\ [], filename \\ @migration) do
    source
    |> to_source_file(filename)
    |> run_check(AppModuleInMigration, params)
  end

  test "flags modules from the app's namespace" do
    """
    defmodule MyApp.Repo.Migrations.BackfillRoles do
      use Ecto.Migration

      alias MyApp.Accounts.User

      def up do
        repo().update_all(User, set: [role: "member"])
        MyApp.Accounts.backfill_roles()
      end
    end
    """
    |> run()
    |> assert_issues(fn issues ->
      assert issues |> Enum.map(& &1.line_no) |> Enum.sort() == [4, 8]
      assert Enum.any?(issues, &(&1.trigger == "MyApp.Accounts.User"))
      assert Enum.any?(issues, &(&1.message =~ "`MyApp.Accounts`"))
    end)
  end

  test "allows the migration module, helper modules, and other namespaces" do
    """
    defmodule MyApp.Repo.Migrations.BackfillRoles do
      use Ecto.Migration

      import MyApp.MigrationHelpers

      def up do
        create_updated_at_trigger(:users)
        execute(&__MODULE__.backfill/0)
        Ecto.Migration.flush()
        MyApp.Repo.Migrations.BackfillRoles.backfill()
      end

      def backfill, do: :ok
    end
    """
    |> run()
    |> refute_issues()
  end

  test "allows the configured suffixes" do
    """
    defmodule MyApp.Repo.Migrations.BackfillRoles do
      use Ecto.Migration

      def up, do: MyApp.MigrationSupport.backfill()
    end
    """
    |> run(allowed_suffixes: ["MigrationSupport"])
    |> refute_issues()
  end

  test "ignores files outside migrations" do
    """
    defmodule MyApp.Seeds do
      def run, do: MyApp.Accounts.backfill_roles()
    end
    """
    |> run([], "lib/my_app/seeds.ex")
    |> refute_issues()
  end
end
