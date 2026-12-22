defmodule Rbtz.CredoChecks.Warning.CastProgrammaticForeignKeyTest do
  use Credo.Test.Case, async: true

  alias Rbtz.CredoChecks.Warning.CastProgrammaticForeignKey

  test "exposes metadata from `use Credo.Check`" do
    assert CastProgrammaticForeignKey.id() |> is_binary()
    assert CastProgrammaticForeignKey.category() == :warning
    assert CastProgrammaticForeignKey.base_priority() == :high
    assert CastProgrammaticForeignKey.explanations()[:check] |> is_binary()
    assert CastProgrammaticForeignKey.param_defaults() |> is_list()
    assert CastProgrammaticForeignKey.param_names() |> is_list()
  end

  test "flags *_id fields in piped and direct cast/3,4 calls" do
    """
    defmodule Sample do
      import Ecto.Changeset

      def changeset(record, attrs) do
        record
        |> cast(attrs, [:title, :owner_id])
        |> Ecto.Changeset.cast(attrs, [:group_id], empty_values: [])
      end

      def other(record, attrs) do
        Ecto.Changeset.cast(record, attrs, [:parent_id])
      end
    end
    """
    |> to_source_file()
    |> run_check(CastProgrammaticForeignKey)
    |> assert_issues(fn issues ->
      assert Enum.map(issues, &{&1.trigger, &1.line_no}) == [
               {":owner_id", 6},
               {":group_id", 7},
               {":parent_id", 11}
             ]
    end)
  end

  test "flags *_id fields in ~w(...)a sigils, ++ lists, and module attributes" do
    """
    defmodule Sample do
      import Ecto.Changeset

      @base [:title]
      @fk_fields ~w(owner_id)a

      def changeset(record, attrs) do
        cast(record, attrs, @base ++ @fk_fields)
      end
    end
    """
    |> to_source_file()
    |> run_check(CastProgrammaticForeignKey)
    |> assert_issue(fn issue ->
      assert issue.trigger == ":owner_id"
      assert issue.line_no == 8
    end)
  end

  test "respects allowed_fields option" do
    """
    defmodule Sample do
      import Ecto.Changeset

      def changeset(record, attrs) do
        cast(record, attrs, [:title, :category_id])
      end
    end
    """
    |> to_source_file()
    |> run_check(CastProgrammaticForeignKey, allowed_fields: [:category_id])
    |> refute_issues()
  end

  test "allows non-foreign-key fields, :id, dynamic lists, undefined attrs, and other functions" do
    """
    defmodule Sample do
      import Ecto.Changeset

      def changeset(record, attrs, dynamic_fields) do
        record
        |> cast(attrs, [:id, :_id, :title, :status])
        |> cast(attrs, dynamic_fields)
        |> cast(attrs, @undefined_fields)
        |> other_fn(attrs, [:owner_id])
      end
    end
    """
    |> to_source_file()
    |> run_check(CastProgrammaticForeignKey)
    |> refute_issues()
  end
end
