defmodule Rbtz.CredoChecks.Warning.MembershipInMapKeysTest do
  use Credo.Test.Case, async: true

  alias Rbtz.CredoChecks.Warning.MembershipInMapKeys

  test "exposes metadata from `use Credo.Check`" do
    assert MembershipInMapKeys.id() |> is_binary()
    assert MembershipInMapKeys.category() |> is_atom()
    assert MembershipInMapKeys.base_priority() |> is_atom()
    assert MembershipInMapKeys.explanations()[:check] |> is_binary()
    assert MembershipInMapKeys.param_defaults() |> is_list()
    assert MembershipInMapKeys.param_names() |> is_list()
  end

  defp run(source) do
    source
    |> to_source_file()
    |> run_check(MembershipInMapKeys)
  end

  test "flags `in Map.keys/1`" do
    """
    defmodule MyApp.Cache do
      def cached?(cache, key), do: key in Map.keys(cache)
    end
    """
    |> run()
    |> assert_issue(fn issue ->
      assert issue.line_no == 2
      assert issue.message =~ "`Map.has_key?/2`"
    end)
  end

  test "flags `not in` and `Enum.member?/2`, called or piped" do
    """
    defmodule MyApp.Cache do
      def missing?(cache, key), do: key not in Map.keys(cache)
      def a?(cache, key), do: Enum.member?(Map.keys(cache), key)
      def b?(cache, key), do: cache |> Map.keys() |> Enum.member?(key)
      def c?(cache, key), do: Map.keys(cache) |> Enum.member?(key)
    end
    """
    |> run()
    |> assert_issues(fn issues ->
      assert issues |> Enum.map(& &1.line_no) |> Enum.sort() == [2, 3, 4, 5]
    end)
  end

  test "does not flag other membership tests" do
    """
    defmodule MyApp.Cache do
      def a?(cache, key), do: Map.has_key?(cache, key)
      def b?(keys, key), do: key in keys
      def c?(cache, value), do: value in Map.values(cache)
      def d?(cache, key), do: Enum.member?(cache, {key, 1})
      def e?(cache), do: cache |> Map.keys() |> Enum.sort()
      def f?(cache, key), do: cache |> Map.values() |> Enum.member?(key)
    end
    """
    |> run()
    |> refute_issues()
  end
end
