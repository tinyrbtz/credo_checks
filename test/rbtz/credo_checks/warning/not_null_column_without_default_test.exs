defmodule Rbtz.CredoChecks.Warning.NotNullColumnWithoutDefaultTest do
  use Credo.Test.Case, async: true

  alias Rbtz.CredoChecks.Warning.NotNullColumnWithoutDefault

  @migration "priv/repo/migrations/20260101000000_alter_users.exs"

  test "exposes metadata from `use Credo.Check`" do
    assert NotNullColumnWithoutDefault.id() |> is_binary()
    assert NotNullColumnWithoutDefault.category() |> is_atom()
    assert NotNullColumnWithoutDefault.base_priority() |> is_atom()
    assert NotNullColumnWithoutDefault.explanations()[:check] |> is_binary()
    assert NotNullColumnWithoutDefault.param_defaults() |> is_list()
    assert NotNullColumnWithoutDefault.param_names() |> is_list()
  end

  defp run(source, filename \\ @migration) do
    source
    |> to_source_file(filename)
    |> run_check(NotNullColumnWithoutDefault)
  end

  test "flags a NOT NULL column added to an existing table without a default" do
    """
    defmodule Repo.Migrations.AlterUsers do
      use Ecto.Migration

      def change do
        alter table(:users) do
          add :role, :text, null: false
        end
      end
    end
    """
    |> run()
    |> assert_issue(fn issue ->
      assert issue.line_no == 6
      assert issue.trigger == "add"
      assert issue.message =~ "`:role`"
    end)
  end

  test "flags `add_if_not_exists`, references, and `timestamps()`" do
    """
    defmodule Repo.Migrations.AlterUsers do
      use Ecto.Migration

      def change do
        alter table("users", prefix: "accounts") do
          add_if_not_exists :role, :text, null: false
          add :team_id, references(:teams), null: false
          timestamps()
        end
      end
    end
    """
    |> run()
    |> assert_issues(fn issues ->
      assert issues |> Enum.map(& &1.line_no) |> Enum.sort() == [6, 7, 8]
      assert Enum.any?(issues, &(&1.trigger == "timestamps"))
    end)
  end

  test "flags a single-statement alter block" do
    """
    defmodule Repo.Migrations.AlterUsers do
      use Ecto.Migration

      def up do
        alter table(:users), do: add(:role, :text, null: false)
      end
    end
    """
    |> run()
    |> assert_issue()
  end

  test "does not flag defaults, nullable columns, `modify`, or tables created in the same migration" do
    """
    defmodule Repo.Migrations.AlterUsers do
      use Ecto.Migration

      def change do
        create table(:teams) do
          add :name, :text, null: false
        end

        alter table(:teams) do
          add :slug, :text, null: false
        end

        create_if_not_exists table("projects")

        alter table("projects") do
          add :name, :text, null: false
          timestamps()
        end

        alter table(:users) do
          add :role, :text, null: false, default: "member"
          add :nickname, :text
          add :bio, :text, null: true
          add :team_id, references(:teams), null: false, default: 1
          modify :email, :text, null: false
          timestamps(default: fragment("now()"))
          timestamps(null: true)
          add :score, :integer, @score_opts
          remove :legacy
        end
      end
    end
    """
    |> run()
    |> refute_issues()
  end

  test "ignores files outside migrations" do
    """
    defmodule MyApp.Setup do
      def change do
        alter table(:users) do
          add :role, :text, null: false
        end
      end
    end
    """
    |> run("lib/my_app/setup.ex")
    |> refute_issues()
  end
end
