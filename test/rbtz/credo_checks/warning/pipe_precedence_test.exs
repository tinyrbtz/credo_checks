defmodule Rbtz.CredoChecks.Warning.PipePrecedenceTest do
  use Credo.Test.Case, async: true

  alias Rbtz.CredoChecks.Warning.PipePrecedence

  test "exposes metadata from `use Credo.Check`" do
    assert PipePrecedence.id() |> is_binary()
    assert PipePrecedence.category() |> is_atom()
    assert PipePrecedence.base_priority() |> is_atom()
    assert PipePrecedence.explanations()[:check] |> is_binary()
    assert PipePrecedence.param_defaults() |> is_list()
    assert PipePrecedence.param_names() |> is_list()
  end

  test "flags `<>` on the left of a pipe" do
    """
    defmodule M do
      def greet(name), do: "Hello " <> name |> String.capitalize()
    end
    """
    |> to_source_file()
    |> run_check(PipePrecedence)
    |> assert_issue(fn issue ->
      assert issue.trigger == "<>"
      assert issue.line_no == 2
      assert issue.message =~ "pipes the whole `<>` expression"
    end)
  end

  test "flags list, membership and arithmetic operators" do
    """
    defmodule M do
      def go(a, b, x) do
        a ++ b |> Enum.uniq()
        a -- b |> Enum.sort()
        x in a |> Kernel.not()
        x not in a |> Kernel.not()
        x + 1 |> Integer.to_string()
        x - 1 |> max(0)
        x * 2 |> div(3)
        x / 2 |> Float.round()
        x ** 2 |> Integer.to_string()
      end
    end
    """
    |> to_source_file()
    |> run_check(PipePrecedence)
    |> assert_issues(fn issues ->
      assert Enum.map(issues, & &1.trigger) ==
               ["++", "--", "in", "not in", "+", "-", "*", "/", "**"]
    end)
  end

  test "flags only the first step of a longer pipeline" do
    """
    defmodule M do
      def go(a, b), do: a <> b |> String.trim() |> String.upcase()
    end
    """
    |> to_source_file()
    |> run_check(PipePrecedence)
    |> assert_issue()
  end

  test "does not flag parenthesized operator expressions" do
    """
    defmodule M do
      def go(a, b, x) do
        ("Hello " <> a) |> String.capitalize()
        (a ++ b) |> Enum.uniq()
        (x not in a) |> Kernel.not()
        (x + 1) |> Integer.to_string()
      end
    end
    """
    |> to_source_file()
    |> run_check(PipePrecedence)
    |> refute_issues()
  end

  test "does not flag ranges, operators whose operand is the pipe, or other pipe heads" do
    """
    defmodule M do
      def go(a, b, x) do
        "Hello " <> (a |> String.capitalize())
        -x |> abs()
        a == b |> Enum.sort()
        a |> Enum.sort() |> Enum.uniq()
        not x |> Kernel.!()
        1..x |> Enum.to_list()
        1..x//2 |> Enum.to_list()
      end
    end
    """
    |> to_source_file()
    |> run_check(PipePrecedence)
    |> refute_issues()
  end

  test "returns no issues when source cannot be parsed" do
    src = Credo.SourceFile.parse("defmodule X do", "lib/x.ex")
    assert PipePrecedence.run(src, []) == []
  end
end
