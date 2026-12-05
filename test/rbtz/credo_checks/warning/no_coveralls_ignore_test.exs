defmodule Rbtz.CredoChecks.Warning.NoCoverallsIgnoreTest do
  use Credo.Test.Case, async: true

  alias Rbtz.CredoChecks.Warning.NoCoverallsIgnore

  test "exposes metadata from `use Credo.Check`" do
    assert NoCoverallsIgnore.id() |> is_binary()
    assert NoCoverallsIgnore.category() |> is_atom()
    assert NoCoverallsIgnore.base_priority() |> is_atom()
    assert NoCoverallsIgnore.explanations()[:check] |> is_binary()
    assert NoCoverallsIgnore.param_defaults() |> is_list()
    assert NoCoverallsIgnore.param_names() |> is_list()
  end

  defp run(source) do
    source
    |> to_source_file()
    |> run_check(NoCoverallsIgnore)
  end

  test "flags every coveralls-ignore marker" do
    """
    defmodule MyApp.Report do
      # coveralls-ignore-start
      def build(rows), do: Enum.map(rows, &inspect/1)
      # coveralls-ignore-stop

      #coveralls-ignore-next-line
      def count(rows), do: length(rows)
    end
    """
    |> run()
    |> assert_issues(fn issues ->
      assert issues |> Enum.map(& &1.line_no) |> Enum.sort() == [2, 4, 6]
      assert Enum.any?(issues, &(&1.trigger == "coveralls-ignore-start"))
    end)
  end

  test "does not flag other comments or the text in strings" do
    ~S'''
    defmodule MyApp.Report do
      # covered by the integration suite
      def build(rows), do: Enum.map(rows, &inspect/1)

      def marker, do: "# coveralls-ignore-start"

      @doc """
      # coveralls-ignore-next-line
      """
      def other, do: :ok
    end
    '''
    |> run()
    |> refute_issues()
  end
end
