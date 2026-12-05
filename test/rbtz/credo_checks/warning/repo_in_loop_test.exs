defmodule Rbtz.CredoChecks.Warning.RepoInLoopTest do
  use Credo.Test.Case, async: true

  alias Rbtz.CredoChecks.Warning.RepoInLoop

  test "exposes metadata from `use Credo.Check`" do
    assert RepoInLoop.id() |> is_binary()
    assert RepoInLoop.category() |> is_atom()
    assert RepoInLoop.base_priority() |> is_atom()
    assert RepoInLoop.explanations()[:check] |> is_binary()
    assert RepoInLoop.param_defaults() |> is_list()
    assert RepoInLoop.param_names() |> is_list()
  end

  defp run(source, filename \\ "lib/my_app/accounts.ex") do
    source
    |> to_source_file(filename)
    |> run_check(RepoInLoop)
  end

  test "flags a Repo call inside an Enum callback" do
    """
    defmodule MyApp.Accounts do
      def teams(users) do
        Enum.map(users, fn user -> MyApp.Repo.get!(MyApp.Team, user.team_id) end)
      end
    end
    """
    |> run()
    |> assert_issue(fn issue ->
      assert issue.line_no == 3
      assert issue.trigger == "Repo.get!"
      assert issue.message =~ "one query per item"
    end)
  end

  test "flags Repo calls in comprehensions, Stream, Task.async_stream, captures, and nested calls" do
    """
    defmodule MyApp.Accounts do
      alias MyApp.Repo

      def a(users), do: for(user <- users, do: Repo.preload(user, :team))
      def b(users), do: users |> Stream.each(&Repo.delete/1) |> Stream.run()
      def c(ids), do: Task.async_stream(ids, fn id -> Repo.get(MyApp.User, id) end)
      def d(users), do: Enum.each(users, fn user -> user |> change() |> Repo.update!() end)
      def e(teams), do: for(team <- teams, user <- Repo.all(Ecto.assoc(team, :users)), do: user)
      def f(users), do: Enum.reduce(users, 0, fn user, n -> n + Repo.aggregate(user, :count) end)
      def g(users), do: for(user <- users, Repo.exists?(user), do: user)
      def h(users), do: for(table <- ["a", "b"], user <- users, do: Repo.query!(table, [user.id]))
      def i(tables), do: Enum.each(@tables, fn t -> Enum.each(tables, &Repo.query!(t, [&1])) end)
    end
    """
    |> run()
    |> assert_issues(fn issues ->
      assert issues |> Enum.map(& &1.line_no) |> Enum.sort() == [4, 5, 6, 7, 8, 9, 10, 11, 12]
    end)
  end

  test "does not flag queries that feed the loop, bulk writes, non-loop callbacks, or loops over a literal list or module attribute" do
    """
    defmodule MyApp.Accounts do
      alias MyApp.Repo

      def a(q), do: Enum.map(Repo.all(q), & &1.email)
      def b(q), do: q |> Repo.all() |> Enum.map(& &1.email)
      def c(q), do: for(user <- Repo.all(q), do: user.email)
      def d(rows), do: rows |> Enum.chunk_every(500) |> Enum.each(&Repo.insert_all(MyApp.User, &1))
      def e(ids), do: Enum.each(ids, fn id -> Repo.update_all(by_id(id), set: [seen: true]) end)
      def f(user), do: Repo.transaction(fn -> Repo.update!(user) end)
      def g(users), do: Enum.reduce(users, Repo.all(MyApp.Team), fn user, acc -> [user | acc] end)
      def h(users), do: Enum.map(users, &MyApp.Cache.get(&1.id))
      def i, do: Enum.each(["holdings", "fmi_holdings"], &Repo.query!("UPDATE " <> &1))
      def j, do: @tables |> Enum.flat_map(fn table -> Repo.query!(table).rows end)
      def k, do: for(table <- @tables, do: Repo.query!(table))
    end
    """
    |> run()
    |> refute_issues()
  end

  test "ignores scripts and tests" do
    """
    for n <- 1..3, do: MyApp.Repo.insert!(%MyApp.User{name: "user"})
    """
    |> run("test/my_app/accounts_test.exs")
    |> refute_issues()
  end
end
