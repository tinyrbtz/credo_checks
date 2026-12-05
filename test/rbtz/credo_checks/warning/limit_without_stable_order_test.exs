defmodule Rbtz.CredoChecks.Warning.LimitWithoutStableOrderTest do
  use Credo.Test.Case, async: true

  alias Rbtz.CredoChecks.Warning.LimitWithoutStableOrder

  test "exposes metadata from `use Credo.Check`" do
    assert LimitWithoutStableOrder.id() |> is_binary()
    assert LimitWithoutStableOrder.category() |> is_atom()
    assert LimitWithoutStableOrder.base_priority() |> is_atom()
    assert LimitWithoutStableOrder.explanations()[:check] |> is_binary()
    assert LimitWithoutStableOrder.param_defaults() |> is_list()
    assert LimitWithoutStableOrder.param_names() |> is_list()
  end

  defp run(source, params \\ []) do
    source
    |> to_source_file()
    |> run_check(LimitWithoutStableOrder, params)
  end

  test "flags a keyword query with `limit:` and no `order_by:`" do
    """
    defmodule MyApp.Posts do
      import Ecto.Query

      def recent, do: from(p in MyApp.Post, where: p.published, limit: 10)
    end
    """
    |> run()
    |> assert_issue(fn issue ->
      assert issue.line_no == 4
      assert issue.trigger == "limit"
      assert issue.message =~ "without `order_by`"
    end)
  end

  test "flags an order without a unique tiebreaker" do
    """
    defmodule MyApp.Posts do
      import Ecto.Query

      def recent do
        MyApp.Post
        |> where([p], p.published)
        |> order_by([p], desc: p.inserted_at)
        |> limit(10)
      end
    end
    """
    |> run()
    |> assert_issue(fn issue ->
      assert issue.line_no == 8
      assert issue.message =~ "unique column"
    end)
  end

  test "flags pipelines from `from/2`, string sources, and `limit(1)` with a non-unique order" do
    """
    defmodule MyApp.Posts do
      import Ecto.Query

      def a, do: from(p in MyApp.Post) |> limit(5)
      def b, do: "posts" |> select([p], p.title) |> Ecto.Query.limit(5)
      def c, do: MyApp.Post |> order_by(:title) |> limit(1)
      def d, do: from(p in MyApp.Post, order_by: [desc: p.score], limit: ^10)
      def e(ids), do: Enum.map(ids, fn id -> from(p in MyApp.Post, where: p.id == ^id, limit: 2) end)
      def f, do: MyApp.Post |> distinct(true) |> select([p], {p.day, p.title}) |> order_by(:day) |> limit(5)
      def g, do: MyApp.Post |> select([p], p.day) |> order_by(:day) |> limit(5)
      def h, do: MyApp.Post |> group_by([p], p.day) |> order_by([p], desc: max(p.score)) |> limit(5)
    end
    """
    |> run()
    |> assert_issues(fn issues ->
      assert issues |> Enum.map(& &1.line_no) |> Enum.sort() == [4, 5, 6, 7, 8, 9, 10, 11]
    end)
  end

  test "does not flag stable orders, distinct ordered selects, grouped queries ordered by their groups, `limit(1)` alone, dynamic orders, or variable bases" do
    """
    defmodule MyApp.Posts do
      import Ecto.Query

      def a, do: from(p in MyApp.Post, order_by: [desc: p.inserted_at, desc: p.id], limit: 10)
      def b, do: MyApp.Post |> order_by(desc: :id) |> limit(10)
      def c, do: MyApp.Post |> limit(10) |> order_by([p], asc: p.title) |> order_by(:id)
      def d, do: from(p in MyApp.Post, limit: 1)
      def e, do: MyApp.Post |> where(published: true) |> limit(1)
      def f(order), do: MyApp.Post |> order_by(^order) |> limit(10)
      def g(query), do: query |> limit(10)
      def h(query), do: from(p in query, limit: 10)
      def i, do: MyApp.Post.published() |> limit(10)
      def j, do: from(p in MyApp.Post, where: p.published)
      def k, do: MyApp.Post |> where(published: true) |> Enum.take(10)
      def l, do: from(p in "posts", order_by: fragment("random()"), limit: 3)
      def m, do: MyApp.Post |> distinct(true) |> select([p], p.day) |> order_by(desc: :day) |> limit(5)
      def n, do: from(p in MyApp.Post, distinct: true, select: {p.day, p.kind}, order_by: [p.kind, p.day], limit: 5)
      def o, do: MyApp.Post |> group_by([p], p.day) |> order_by([p], desc: p.day) |> limit(5) |> select([p], count(p.id))
      def p, do: from(p in MyApp.Post, group_by: [p.day, p.kind], order_by: [p.kind, p.day], limit: 5, select: count(p.id))
    end
    """
    |> run()
    |> refute_issues()
  end

  test "accepts configured unique fields" do
    """
    defmodule MyApp.Posts do
      import Ecto.Query

      def recent, do: MyApp.Post |> order_by(desc: :inserted_at, asc: :slug) |> limit(10)
    end
    """
    |> run(unique_fields: [:id, :slug])
    |> refute_issues()
  end
end
