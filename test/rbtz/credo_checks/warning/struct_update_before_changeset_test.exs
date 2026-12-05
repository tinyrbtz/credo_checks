defmodule Rbtz.CredoChecks.Warning.StructUpdateBeforeChangesetTest do
  use Credo.Test.Case, async: true

  alias Rbtz.CredoChecks.Warning.StructUpdateBeforeChangeset

  test "exposes metadata from `use Credo.Check`" do
    assert StructUpdateBeforeChangeset.id() |> is_binary()
    assert StructUpdateBeforeChangeset.category() |> is_atom()
    assert StructUpdateBeforeChangeset.base_priority() |> is_atom()
    assert StructUpdateBeforeChangeset.explanations()[:check] |> is_binary()
    assert StructUpdateBeforeChangeset.param_defaults() |> is_list()
    assert StructUpdateBeforeChangeset.param_names() |> is_list()
  end

  defp run(source) do
    source
    |> to_source_file()
    |> run_check(StructUpdateBeforeChangeset)
  end

  test "flags a struct update piped into a changeset function" do
    """
    defmodule MyApp.Accounts do
      def rename(user, attrs) do
        %{user | renamed: true}
        |> MyApp.User.changeset(attrs)
        |> MyApp.Repo.update()
      end
    end
    """
    |> run()
    |> assert_issue(fn issue ->
      assert issue.line_no == 4
      assert issue.message =~ "`put_change/3`"
    end)
  end

  test "flags every form of updating the struct before building a changeset" do
    """
    defmodule MyApp.Accounts do
      import Ecto.Changeset

      def a(user, attrs), do: MyApp.User.changeset(%{user | renamed: true}, attrs)
      def b(user, attrs), do: user |> Map.put(:renamed, true) |> MyApp.User.changeset(attrs)
      def c(user, attrs), do: registration_changeset(Map.merge(user, attrs), attrs)
      def d(user), do: user |> struct(renamed: true) |> change()
      def e(user), do: Ecto.Changeset.change(struct!(user, renamed: true), %{})
      def f(user, attrs), do: cast(%{user | renamed: true}, attrs, [:name])
    end
    """
    |> run()
    |> assert_issues(fn issues ->
      assert issues |> Enum.map(& &1.line_no) |> Enum.sort() == [4, 5, 6, 7, 8, 9]
    end)
  end

  test "does not flag changes made through the changeset" do
    """
    defmodule MyApp.Accounts do
      import Ecto.Changeset

      def a(user, attrs), do: user |> MyApp.User.changeset(attrs) |> put_change(:renamed, true)
      def b(user, attrs), do: MyApp.User.changeset(%MyApp.User{org_id: 1}, attrs)
      def c(user, attrs), do: %{user | renamed: true} |> MyApp.User.to_map()
      def d(user), do: user |> Map.put(:renamed, true) |> Map.take([:renamed])
      def e(changeset), do: changeset |> change() |> MyApp.Repo.update()
      def f(user, attrs), do: Ecto.Type.cast(Map.put(user, :x, 1), attrs)
      def g(attrs), do: Enum.map(attrs, &change/1)
      def h(fun, user), do: fun.(Map.put(user, :renamed, true))
      def i(attrs), do: attrs |> Map.put(:renamed, true) |> MyApp.User.signup_changeset()
      def j(user, attrs), do: user |> MyApp.User.changeset(Map.merge(attrs, %{renamed: true}))
      def k(ids, attrs), do: MyApp.User |> struct!(ids) |> MyApp.User.changeset(attrs)
      def l(ids, attrs), do: MyApp.User.changeset(struct(MyApp.User, ids), attrs)
    end
    """
    |> run()
    |> refute_issues()
  end
end
