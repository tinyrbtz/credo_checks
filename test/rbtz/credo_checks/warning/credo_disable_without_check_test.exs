defmodule Rbtz.CredoChecks.Warning.CredoDisableWithoutCheckTest do
  use Credo.Test.Case, async: true

  alias Rbtz.CredoChecks.Warning.CredoDisableWithoutCheck

  test "exposes metadata from `use Credo.Check`" do
    assert CredoDisableWithoutCheck.id() |> is_binary()
    assert CredoDisableWithoutCheck.category() |> is_atom()
    assert CredoDisableWithoutCheck.base_priority() |> is_atom()
    assert CredoDisableWithoutCheck.explanations()[:check] |> is_binary()
    assert CredoDisableWithoutCheck.param_defaults() |> is_list()
    assert CredoDisableWithoutCheck.param_names() |> is_list()
  end

  defp run(source) do
    source
    |> to_source_file()
    |> run_check(CredoDisableWithoutCheck)
  end

  test "flags a disable comment that names no check" do
    """
    defmodule MyApp.Report do
      # credo:disable-for-next-line
      def build(rows), do: Enum.map(rows, &inspect/1)
    end
    """
    |> run()
    |> assert_issue(fn issue ->
      assert issue.line_no == 2
      assert issue.trigger == "credo:disable-for-next-line"
    end)
  end

  test "flags every bare disable instruction" do
    """
    # credo:disable-for-this-file
    defmodule MyApp.Report do
      def build(rows), do: Enum.map(rows, &inspect/1)
      # credo:disable-for-previous-line
      #credo:disable-for-lines:3
      def count(rows), do: length(rows)
    end
    """
    |> run()
    |> assert_issues(fn issues ->
      assert issues |> Enum.map(& &1.line_no) |> Enum.sort() == [1, 4, 5]
    end)
  end

  test "does not flag disables that name a check, or the text in strings" do
    ~S'''
    # credo:disable-for-this-file Credo.Check.Readability.Specs
    defmodule MyApp.Report do
      # credo:disable-for-next-line Credo.Check.Warning.IoInspect
      def build(rows), do: IO.inspect(rows)

      # credo:disable-for-lines:2 /Refactor/
      def count(rows), do: length(rows)

      def doc, do: "# credo:disable-for-next-line"

      @doc """
      # credo:disable-for-this-file
      """
      def other, do: :ok
    end
    '''
    |> run()
    |> refute_issues()
  end
end
