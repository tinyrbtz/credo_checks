defmodule Rbtz.CredoChecks.Warning.UnescapedLikeInputTest do
  use Credo.Test.Case, async: true

  alias Rbtz.CredoChecks.Warning.UnescapedLikeInput

  test "exposes metadata from `use Credo.Check`" do
    assert UnescapedLikeInput.id() |> is_binary()
    assert UnescapedLikeInput.category() |> is_atom()
    assert UnescapedLikeInput.base_priority() |> is_atom()
    assert UnescapedLikeInput.explanations()[:check] |> is_binary()
    assert UnescapedLikeInput.param_defaults() |> is_list()
    assert UnescapedLikeInput.param_names() |> is_list()
  end

  defp run(source, params \\ []) do
    source
    |> to_source_file()
    |> run_check(UnescapedLikeInput, params)
  end

  test "flags an interpolated `ilike` pattern" do
    ~S"""
    defmodule MyApp.Search do
      import Ecto.Query

      def by_name(query, search) do
        where(query, [t], ilike(t.name, ^"%#{search}%"))
      end
    end
    """
    |> run()
    |> assert_issue(fn issue ->
      assert issue.line_no == 5
      assert issue.trigger == "ilike"
      assert issue.message =~ "`escape_like/1`"
    end)
  end

  test "flags concatenated and keyword-query patterns" do
    ~S"""
    defmodule MyApp.Search do
      import Ecto.Query

      def a(query, search), do: where(query, [t], like(t.name, ^("%" <> search <> "%")))

      def b(search) do
        from t in "topics", where: ilike(t.name, ^"#{search}%"), select: t.id
      end

      def c(query, search), do: where(query, [t], ilike(t.name, ^"%#{String.trim(search)}"))
    end
    """
    |> run()
    |> assert_issues(fn issues ->
      assert issues |> Enum.map(& &1.line_no) |> Enum.sort() == [4, 7, 10]
    end)
  end

  test "does not flag escaped input, constants, or patterns passed whole" do
    ~S"""
    defmodule MyApp.Search do
      import Ecto.Query

      @prefix "news"

      def a(query, search), do: where(query, [t], ilike(t.name, ^"%#{escape_like(search)}%"))
      def b(query, search), do: where(query, [t], ilike(t.name, ^"%#{MyApp.Like.escape_like(search)}%"))
      def c(query, search), do: where(query, [t], ilike(t.name, ^"%#{search |> escape_like()}%"))
      def d(query, search), do: where(query, [t], like(t.name, ^("%" <> escape_like(search))))
      def e(query), do: where(query, [t], ilike(t.name, ^"#{@prefix}%"))
      def f(query, pattern), do: where(query, [t], ilike(t.name, ^pattern))
      def g(query), do: where(query, [t], ilike(t.name, "news%"))
      def h(query, search), do: where(query, [t], t.name == ^"#{search}")
    end
    """
    |> run()
    |> refute_issues()
  end

  test "accepts configured escape functions" do
    ~S"""
    defmodule MyApp.Search do
      import Ecto.Query

      def by_name(query, search) do
        where(query, [t], ilike(t.name, ^"%#{sanitize_like(search)}%"))
      end
    end
    """
    |> run(escape_functions: [:sanitize_like])
    |> refute_issues()
  end
end
