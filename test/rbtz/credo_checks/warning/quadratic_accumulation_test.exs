defmodule Rbtz.CredoChecks.Warning.QuadraticAccumulationTest do
  use Credo.Test.Case, async: true

  alias Rbtz.CredoChecks.Warning.QuadraticAccumulation

  test "exposes metadata from `use Credo.Check`" do
    assert QuadraticAccumulation.id() |> is_binary()
    assert QuadraticAccumulation.category() |> is_atom()
    assert QuadraticAccumulation.base_priority() |> is_atom()
    assert QuadraticAccumulation.explanations()[:check] |> is_binary()
    assert QuadraticAccumulation.param_defaults() |> is_list()
    assert QuadraticAccumulation.param_names() |> is_list()
  end

  defp run(source) do
    source
    |> to_source_file()
    |> run_check(QuadraticAccumulation)
  end

  test "flags appending to the accumulator in `Enum.reduce/3`" do
    """
    defmodule MyApp.Lines do
      def build(rows) do
        Enum.reduce(rows, [], fn row, acc -> acc ++ [String.trim(row)] end)
      end
    end
    """
    |> run()
    |> assert_issue(fn issue ->
      assert issue.line_no == 3
      assert issue.trigger == "++"
      assert issue.message =~ "`Enum.reverse/1`"
    end)
  end

  test "flags reduce variants, `for reduce:`, and recursive functions" do
    """
    defmodule MyApp.Lines do
      def a(rows), do: rows |> Enum.reduce_while([], fn row, acc -> {:cont, acc ++ [row]} end)
      def b(rows), do: Enum.map_reduce(rows, [], fn row, seen -> {row, seen ++ [row]} end)
      def c(rows), do: Enum.reduce(rows, %{list: []}, fn row, acc -> %{acc | list: acc.list ++ [row]} end)
      def d(rows), do: for(row <- rows, reduce: [], do: (acc -> acc ++ [row]))

      def e(rows), do: Enum.reduce(rows, [], fn row, acc when is_binary(row) -> acc ++ [row] end)

      defp f([], acc), do: acc
      defp f([row | rest], acc), do: f(rest, acc ++ [row])

      defp g([row | rest], acc) when is_binary(row) do
        acc = acc ++ String.split(row)
        g(rest, acc)
      end
    end
    """
    |> run()
    |> assert_issues(fn issues ->
      assert issues |> Enum.map(& &1.line_no) |> Enum.sort() == [2, 3, 4, 5, 7, 10, 13]
    end)
  end

  test "does not flag prepends, single appends, or appends to non-accumulators" do
    """
    defmodule MyApp.Lines do
      def a(rows), do: Enum.reduce(rows, [], fn row, acc -> [row | acc] end) |> Enum.reverse()
      def b(rows), do: Enum.reduce(rows, [], fn row, acc -> [row] ++ acc end)
      def c(rows, tail), do: Enum.map(rows, fn row -> row ++ tail end)
      def d(rows, tail), do: rows ++ tail
      def e(rows), do: Enum.reduce(rows, "", fn row, acc -> acc <> row end)
      def f(rows), do: Enum.reduce(rows, [], fn row, _acc -> row ++ [1] end)

      defp g([], acc, tail), do: acc ++ tail
      defp g([row | rest], acc, tail), do: g(rest, [row | acc], tail)

      def h(acc, row), do: acc ++ [row]
      def i(acc), do: i(acc, []) ++ [1]
      def i(acc, tail), do: acc ++ tail
      def j(rows), do: Enum.reduce(rows, &+/2)
      def k, do: [1] ++ [2]
      defp l([row | rest]), do: row ++ l(rest)
      defp m([row | rest], acc), do: m(rest, m(row, []) ++ acc)
    end
    """
    |> run()
    |> refute_issues()
  end
end
