defmodule Rbtz.CredoChecks.Warning.RepoAllThenTrimTest do
  use Credo.Test.Case, async: true

  alias Rbtz.CredoChecks.Warning.RepoAllThenTrim

  test "exposes metadata from `use Credo.Check`" do
    assert RepoAllThenTrim.id() |> is_binary()
    assert RepoAllThenTrim.category() |> is_atom()
    assert RepoAllThenTrim.base_priority() |> is_atom()
    assert RepoAllThenTrim.explanations()[:check] |> is_binary()
    assert RepoAllThenTrim.param_defaults() |> is_list()
    assert RepoAllThenTrim.param_names() |> is_list()
  end

  defp run(source) do
    source
    |> to_source_file()
    |> run_check(RepoAllThenTrim)
  end

  test "flags filtering the result of `Repo.all/1` in memory" do
    """
    defmodule MyApp.Accounts do
      def active(query) do
        query
        |> MyApp.Repo.all()
        |> Enum.filter(& &1.active)
      end
    end
    """
    |> run()
    |> assert_issue(fn issue ->
      assert issue.line_no == 5
      assert issue.trigger == "Repo.all"
      assert issue.message =~ "`Enum.filter`"
    end)
  end

  test "flags every in-memory trim of a loaded result" do
    """
    defmodule MyApp.Accounts do
      alias MyApp.Repo

      def a(q), do: q |> Repo.all() |> Enum.count()
      def b(q), do: q |> Repo.all() |> length()
      def c(q), do: Repo.all(q) |> hd()
      def d(q), do: q |> Repo.all() |> List.first()
      def e(q), do: q |> Repo.all() |> Enum.sort_by(& &1.inserted_at) |> Enum.take(5)
      def f(q), do: q |> Repo.all() |> Enum.map(& &1.email)
      def g(q), do: q |> Repo.all() |> Enum.map(fn user -> user.email end)
      def h(q), do: Enum.find(Repo.all(q), &(&1.id == 1))
      def i(q), do: length(Repo.all(q))
      def j(q), do: q |> Repo.all() |> Enum.empty?()
      def k(q), do: q |> Repo.all(prefix: "tenant") |> Enum.max_by(& &1.score)
    end
    """
    |> run()
    |> assert_issues(fn issues ->
      assert issues |> Enum.map(& &1.line_no) |> Enum.sort() == Enum.to_list(4..14)
    end)
  end

  test "does not flag whole-result transforms or other sources" do
    """
    defmodule MyApp.Accounts do
      alias MyApp.Repo

      def a(q), do: q |> Repo.all() |> Enum.map(&to_string/1)
      def b(q), do: q |> Repo.all() |> Enum.map(&{&1.id, &1.email})
      def c(q), do: q |> Repo.all() |> Enum.group_by(& &1.team_id)
      def d(q), do: q |> Repo.all() |> Repo.preload(:team)
      def e(users), do: users |> Enum.filter(& &1.active) |> length()
      def f(q), do: q |> MyApp.Cache.all() |> Enum.count()
      def g(q), do: q |> Repo.all() |> Enum.map(fn user -> {user.id, user.email} end)
      def h(q), do: Enum.map(Repo.all(q), &Atom.to_string/1)
    end
    """
    |> run()
    |> refute_issues()
  end
end
