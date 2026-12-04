defmodule Rbtz.CredoChecks.Design.NoSpecsTest do
  use Credo.Test.Case, async: true

  alias Rbtz.CredoChecks.Design.NoSpecs

  test "exposes metadata from `use Credo.Check`" do
    assert NoSpecs.id() |> is_binary()
    assert NoSpecs.category() |> is_atom()
    assert NoSpecs.base_priority() |> is_atom()
    assert NoSpecs.explanations()[:check] |> is_binary()
    assert NoSpecs.param_defaults() |> is_list()
    assert NoSpecs.param_names() |> is_list()
  end

  test "flags every `@spec`" do
    """
    defmodule MyApp.Parser do
      @spec parse(String.t()) :: {:ok, map()} | {:error, term()}
      def parse(json), do: JSON.decode(json)

      @spec size(map()) :: non_neg_integer()
      defp size(map), do: map_size(map)
    end
    """
    |> to_source_file("lib/my_app/parser.ex")
    |> run_check(NoSpecs)
    |> assert_issues(fn issues ->
      assert Enum.map(issues, & &1.line_no) == [2, 5]
      assert hd(issues).trigger == "@spec"
    end)
  end

  test "does not flag types, callbacks or other attributes" do
    """
    defmodule MyApp.Store do
      @type key :: String.t()
      @typep entry :: {key(), term()}
      @opaque t :: %{optional(key()) => term()}
      @callback fetch(key()) :: {:ok, term()} | :error
      @macrocallback build(term()) :: Macro.t()
      @doc "Fetches a key."
      @spec_version 1
      def spec, do: @spec_version
    end
    """
    |> to_source_file("lib/my_app/store.ex")
    |> run_check(NoSpecs)
    |> refute_issues()
  end

  test "returns no issues when source cannot be parsed" do
    src = Credo.SourceFile.parse("defmodule X do", "lib/x.ex")
    assert NoSpecs.run(src, []) == []
  end
end
