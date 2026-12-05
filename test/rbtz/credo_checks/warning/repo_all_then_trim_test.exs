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

  defp run(source, filename \\ "lib/my_app/accounts.ex") do
    source
    |> to_source_file(filename)
    |> run_check(RepoAllThenTrim)
  end

  test "flags counting the result of `Repo.all/1` in memory" do
    """
    defmodule MyApp.Accounts do
      def active_count(query) do
        query
        |> MyApp.Repo.all()
        |> Enum.count()
      end
    end
    """
    |> run()
    |> assert_issue(fn issue ->
      assert issue.line_no == 5
      assert issue.trigger == "Repo.all"
      assert issue.message =~ "`Enum.count`"
    end)
  end

  test "flags every reduction the query could do" do
    """
    defmodule MyApp.Accounts do
      alias MyApp.Repo

      def a(q), do: q |> Repo.all() |> length()
      def b(q), do: Repo.all(q) |> hd()
      def c(q), do: q |> Repo.all() |> List.first()
      def d(q), do: q |> Repo.all() |> List.last()
      def e(q), do: q |> Repo.all() |> Enum.take(5)
      def f(q), do: q |> Repo.all() |> Enum.at(0)
      def g(q), do: length(Repo.all(q))
      def h(q), do: q |> Repo.all() |> Enum.empty?()
      def i(q), do: q |> Repo.all() |> Enum.any?()
      def j(q), do: q |> Repo.all(prefix: "tenant") |> Enum.sum()
      def k(q), do: q |> Repo.all() |> Enum.max()
      def l(q), do: Enum.min(Repo.all(q))
    end
    """
    |> run()
    |> assert_issues(fn issues ->
      assert issues |> Enum.map(& &1.line_no) |> Enum.sort() == Enum.to_list(4..15)
    end)
  end

  test "does not flag callbacks, whole-result transforms, other sources, or tests" do
    """
    defmodule MyApp.Accounts do
      alias MyApp.Repo

      def a(q), do: q |> Repo.all() |> Enum.filter(&active?/1)
      def b(q), do: q |> Repo.all() |> Enum.reject(& &1.deleted)
      def c(q), do: q |> Repo.all() |> Enum.sort_by(&Enum.find_index(@ids, fn id -> id == &1.id end))
      def d(q), do: q |> Repo.all() |> Enum.sort()
      def e(q), do: q |> Repo.all() |> Enum.count(&match?({:ok, _}, delete(&1)))
      def f(q), do: q |> Repo.all() |> Enum.any?(&expired?/1)
      def g(q), do: q |> Repo.all() |> Enum.map(& &1.email)
      def h(q), do: q |> Repo.all() |> Enum.max_by(& &1.score)
      def i(q), do: q |> Repo.all() |> Enum.at(0, nil)
      def j(q), do: q |> Repo.all() |> Repo.preload(:team)
      def k(users), do: users |> Enum.filter(& &1.active) |> length()
      def l(q), do: q |> MyApp.Cache.all() |> Enum.count()
    end
    """
    |> run()
    |> refute_issues()

    """
    defmodule MyApp.AccountsTest do
      test "lists users", do: assert(MyApp.User |> MyApp.Repo.all() |> length() == 1)
    end
    """
    |> run("test/my_app/accounts_test.exs")
    |> refute_issues()
  end
end
