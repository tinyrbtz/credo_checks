defmodule Rbtz.CredoChecks.Warning.NilUnsafeUpdateChangeTest do
  use Credo.Test.Case, async: true

  alias Rbtz.CredoChecks.Warning.NilUnsafeUpdateChange

  test "exposes metadata from `use Credo.Check`" do
    assert NilUnsafeUpdateChange.id() |> is_binary()
    assert NilUnsafeUpdateChange.category() == :warning
    assert NilUnsafeUpdateChange.base_priority() == :high
    assert NilUnsafeUpdateChange.explanations()[:check] |> is_binary()
    assert NilUnsafeUpdateChange.param_defaults() |> is_list()
    assert NilUnsafeUpdateChange.param_names() |> is_list()
  end

  test "flags piped update_change with &String.trim/1, &String.upcase/1, &String.downcase/1" do
    """
    defmodule Sample do
      import Ecto.Changeset

      def normalize(changeset) do
        changeset
        |> update_change(:name, &String.trim/1)
        |> update_change(:code, &String.upcase/1)
        |> update_change(:email, &String.downcase/1)
      end
    end
    """
    |> to_source_file()
    |> run_check(NilUnsafeUpdateChange)
    |> assert_issues(fn issues ->
      assert Enum.map(issues, &{&1.trigger, &1.line_no}) == [
               {"String.trim", 6},
               {"String.upcase", 7},
               {"String.downcase", 8}
             ]
    end)
  end

  test "flags qualified Ecto.Changeset.update_change/3 direct and piped calls" do
    """
    defmodule Sample do
      def normalize(changeset) do
        changeset = Ecto.Changeset.update_change(changeset, :name, &String.trim_leading/1)
        changeset |> Ecto.Changeset.update_change(:email, &String.trim_trailing/1)
      end
    end
    """
    |> to_source_file()
    |> run_check(NilUnsafeUpdateChange)
    |> assert_issues(2)
  end

  test "flags shorthand capture &String.trim(&1)" do
    """
    defmodule Sample do
      def normalize(changeset) do
        Ecto.Changeset.update_change(changeset, :name, &String.trim(&1))
      end
    end
    """
    |> to_source_file()
    |> run_check(NilUnsafeUpdateChange)
    |> assert_issue(fn issue ->
      assert issue.trigger == "String.trim"
      assert issue.line_no == 3
    end)
  end

  test "allows nil-safe callbacks and other functions" do
    """
    defmodule Sample do
      import Ecto.Changeset

      def normalize(changeset) do
        changeset
        |> update_change(:name, &(&1 && String.trim(&1)))
        |> update_change(:email, fn
          value when is_binary(value) -> String.downcase(value)
          value -> value
        end)
        |> update_change(:count, &Integer.to_string/1)
        |> other_fn(:name, &String.trim/1)
      end
    end
    """
    |> to_source_file()
    |> run_check(NilUnsafeUpdateChange)
    |> refute_issues()
  end
end
