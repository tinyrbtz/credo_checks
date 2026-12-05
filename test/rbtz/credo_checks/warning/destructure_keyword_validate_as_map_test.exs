defmodule Rbtz.CredoChecks.Warning.DestructureKeywordValidateAsMapTest do
  use Credo.Test.Case, async: true

  alias Rbtz.CredoChecks.Warning.DestructureKeywordValidateAsMap

  test "exposes metadata from `use Credo.Check`" do
    assert DestructureKeywordValidateAsMap.id() |> is_binary()
    assert DestructureKeywordValidateAsMap.category() |> is_atom()
    assert DestructureKeywordValidateAsMap.base_priority() |> is_atom()
    assert DestructureKeywordValidateAsMap.explanations()[:check] |> is_binary()
    assert DestructureKeywordValidateAsMap.param_defaults() |> is_list()
    assert DestructureKeywordValidateAsMap.param_names() |> is_list()
  end

  test "flags a keyword-list pattern bound to a direct call" do
    ~S'''
    defmodule MyMod do
      def go(opts) do
        [foo: foo, bar: bar] = Keyword.validate!(opts, foo: 1, bar: 2)
        {foo, bar}
      end
    end
    '''
    |> to_source_file()
    |> run_check(DestructureKeywordValidateAsMap)
    |> assert_issue(fn issue -> assert issue.line_no == 3 end)
  end

  test "flags a keyword-list pattern bound to a piped call" do
    ~S'''
    defmodule MyMod do
      def go(opts) do
        [foo: foo] = opts |> Keyword.validate!(foo: 1)
        foo
      end
    end
    '''
    |> to_source_file()
    |> run_check(DestructureKeywordValidateAsMap)
    |> assert_issue()
  end

  test "flags a keyword-list pattern even when the result is sorted first" do
    ~S'''
    defmodule MyMod do
      def go(opts) do
        [bar: bar, foo: foo] = opts |> Keyword.validate!(foo: 1, bar: 2) |> Enum.sort()
        {foo, bar}
      end
    end
    '''
    |> to_source_file()
    |> run_check(DestructureKeywordValidateAsMap)
    |> assert_issue()
  end

  test "flags a keyword-list pattern in a `with` clause" do
    ~S'''
    defmodule MyMod do
      def go(opts) do
        with [foo: foo, bar: bar] <- Keyword.validate!(opts, foo: 1, bar: 2) do
          {foo, bar}
        end
      end
    end
    '''
    |> to_source_file()
    |> run_check(DestructureKeywordValidateAsMap)
    |> assert_issue()
  end

  test "does not flag a map pattern" do
    ~S'''
    defmodule MyMod do
      def go(opts) do
        %{bar: bar, foo: foo} = opts |> Keyword.validate!(foo: 1, bar: 2) |> Map.new()
        {foo, bar}
      end
    end
    '''
    |> to_source_file()
    |> run_check(DestructureKeywordValidateAsMap)
    |> refute_issues()
  end

  test "does not flag binding the result to a variable" do
    ~S'''
    defmodule MyMod do
      def go(opts) do
        opts = Keyword.validate!(opts, foo: 1)
        Keyword.fetch!(opts, :foo)
      end
    end
    '''
    |> to_source_file()
    |> run_check(DestructureKeywordValidateAsMap)
    |> refute_issues()
  end

  test "does not flag a keyword-list pattern bound to something else" do
    ~S'''
    defmodule MyMod do
      def go(opts) do
        [foo: foo] = opts |> Keyword.take([:foo]) |> Enum.sort()
        foo
      end
    end
    '''
    |> to_source_file()
    |> run_check(DestructureKeywordValidateAsMap)
    |> refute_issues()
  end

  test "does not flag a bare call" do
    ~S'''
    defmodule MyMod do
      def go(opts) do
        Keyword.validate!(opts, [:foo, :bar])
        :ok
      end
    end
    '''
    |> to_source_file()
    |> run_check(DestructureKeywordValidateAsMap)
    |> refute_issues()
  end

  test "does not flag calls through an aliased `Keyword` (known limitation)" do
    ~S'''
    defmodule MyMod do
      alias Keyword, as: K

      def go(opts) do
        [foo: foo, bar: bar] = K.validate!(opts, foo: 1, bar: 2)
        {foo, bar}
      end
    end
    '''
    |> to_source_file()
    |> run_check(DestructureKeywordValidateAsMap)
    |> refute_issues()
  end
end
