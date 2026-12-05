defmodule Rbtz.CredoChecks.Warning.SortToPickOneTest do
  use Credo.Test.Case, async: true

  alias Rbtz.CredoChecks.Warning.SortToPickOne

  test "exposes metadata from `use Credo.Check`" do
    assert SortToPickOne.id() |> is_binary()
    assert SortToPickOne.category() |> is_atom()
    assert SortToPickOne.base_priority() |> is_atom()
    assert SortToPickOne.explanations()[:check] |> is_binary()
    assert SortToPickOne.param_defaults() |> is_list()
    assert SortToPickOne.param_names() |> is_list()
  end

  defp run(source) do
    source
    |> to_source_file()
    |> run_check(SortToPickOne)
  end

  test "flags sorting a list to take its first element" do
    """
    defmodule MyApp.Scores do
      def best(scores), do: scores |> Enum.sort(:desc) |> hd()
    end
    """
    |> run()
    |> assert_issue(fn issue ->
      assert issue.line_no == 2
      assert issue.message =~ "`Enum.min/max`"
    end)
  end

  test "flags every way of picking one element from a sorted list" do
    """
    defmodule MyApp.Scores do
      def a(rows), do: rows |> Enum.sort_by(&elem(&1, 1)) |> List.first()
      def b(rows), do: rows |> Enum.sort() |> List.last()
      def c(rows), do: rows |> Enum.sort() |> Enum.at(0)
      def d(rows), do: rows |> Enum.sort() |> Enum.at(-1)
      def e(rows), do: rows |> Enum.sort() |> Enum.take(1)
      def f(rows), do: rows |> Enum.sort() |> Enum.take(-1)
      def g(rows), do: rows |> Enum.sort() |> Enum.reverse() |> hd()
      def h(rows), do: Enum.sort(rows) |> hd()
      def i(rows), do: hd(Enum.sort(rows))
      def j(rows), do: List.first(Enum.sort_by(rows, &elem(&1, 1)))
      def k(rows), do: Enum.at(Enum.sort(rows), 0)
      def l(rows), do: hd(Enum.reverse(Enum.sort(rows)))
    end
    """
    |> run()
    |> assert_issues(fn issues -> assert length(issues) == 12 end)
  end

  test "does not flag other uses of a sorted list" do
    """
    defmodule MyApp.Scores do
      def a(rows), do: rows |> Enum.sort() |> Enum.take(3)
      def b(rows), do: rows |> Enum.sort() |> Enum.at(1)
      def c(rows), do: rows |> Enum.map(&elem(&1, 1)) |> hd()
      def d(rows), do: rows |> Enum.reverse() |> hd()
      def e(rows), do: rows |> Enum.sort() |> Enum.map(&elem(&1, 1))
      def f(rows), do: Enum.at(rows, 0)
      def g(rows, n), do: rows |> Enum.sort() |> Enum.at(n)
      def h(rows), do: rows |> Enum.min()
      def i(rows), do: Enum.map(rows, &Enum.at/2)
    end
    """
    |> run()
    |> refute_issues()
  end
end
