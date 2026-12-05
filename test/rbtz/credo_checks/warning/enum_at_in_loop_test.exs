defmodule Rbtz.CredoChecks.Warning.EnumAtInLoopTest do
  use Credo.Test.Case, async: true

  alias Rbtz.CredoChecks.Warning.EnumAtInLoop

  test "exposes metadata from `use Credo.Check`" do
    assert EnumAtInLoop.id() |> is_binary()
    assert EnumAtInLoop.category() |> is_atom()
    assert EnumAtInLoop.base_priority() |> is_atom()
    assert EnumAtInLoop.explanations()[:check] |> is_binary()
    assert EnumAtInLoop.param_defaults() |> is_list()
    assert EnumAtInLoop.param_names() |> is_list()
  end

  defp run(source) do
    source
    |> to_source_file()
    |> run_check(EnumAtInLoop)
  end

  test "flags indexing a list by a `for` generator" do
    """
    defmodule MyApp.Pairs do
      def pairs(xs, ys) do
        for i <- 0..(length(xs) - 1), do: {Enum.at(xs, i), Enum.at(ys, i)}
      end
    end
    """
    |> run()
    |> assert_issues(fn issues ->
      assert length(issues) == 2
      assert Enum.all?(issues, &(&1.line_no == 3 and &1.trigger == "Enum.at"))
      assert hd(issues).message =~ "`Enum.with_index/2`"
    end)
  end

  test "flags indexing inside Enum and Stream callbacks, captures, and pipes" do
    """
    defmodule MyApp.Pairs do
      def a(xs, ys), do: Enum.map(Enum.with_index(xs), fn {x, i} -> {x, Enum.at(ys, i)} end)
      def b(xs, n), do: 0..n |> Stream.map(fn i -> xs |> Enum.fetch!(i + 1) end) |> Enum.to_list()
      def c(xs, n), do: Enum.map(0..n, &Enum.at(xs, &1))
      def d(xs, n), do: for(i <- 0..n, reduce: 0, do: (acc -> acc + Enum.fetch(xs, i)))
      def e(xs, n), do: for(i <- 0..n, reduce: [], do: (acc -> [Enum.at(xs, i) | acc]))
    end
    """
    |> run()
    |> assert_issues(fn issues ->
      assert issues |> Enum.map(& &1.line_no) |> Enum.sort() == [2, 3, 4, 5, 6]
    end)
  end

  test "does not flag fixed indexes, the loop's own elements, or non-loop callbacks" do
    """
    defmodule MyApp.Pairs do
      def a(rows), do: Enum.map(rows, fn row -> Enum.at(row, 2) end)
      def b(rows), do: for(row <- rows, i <- 0..2, do: Enum.at(row, i))
      def c(grid), do: Enum.map(grid, fn row -> Enum.map(0..2, fn j -> Enum.at(row, j) end) end)
      def d(xs, i), do: Enum.at(xs, i)
      def e(xs, i), do: Task.async(fn -> Enum.at(xs, i) end)
      def f(xs, n), do: Enum.map(0..n, &(&1 * 2)) |> Enum.at(1)
      def g(xs, n), do: Enum.map(0..n, &Integer.to_string/1)
      def h(xs, n), do: for(_ <- 0..n, do: Enum.at(xs, 0))
      def i(xs), do: Enum.map(xs, fn _ -> :ok end)
      def j(rows, indexes), do: Enum.zip_with(rows, indexes, &Enum.at/2)
    end
    """
    |> run()
    |> refute_issues()
  end
end
