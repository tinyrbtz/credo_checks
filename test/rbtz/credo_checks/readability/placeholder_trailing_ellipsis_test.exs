defmodule Rbtz.CredoChecks.Readability.PlaceholderTrailingEllipsisTest do
  use Credo.Test.Case, async: true

  alias Rbtz.CredoChecks.Readability.PlaceholderTrailingEllipsis

  test "exposes metadata from `use Credo.Check`" do
    assert PlaceholderTrailingEllipsis.id() |> is_binary()
    assert PlaceholderTrailingEllipsis.category() == :readability
    assert PlaceholderTrailingEllipsis.base_priority() == :normal
    assert PlaceholderTrailingEllipsis.explanations()[:check] |> is_binary()
    assert PlaceholderTrailingEllipsis.param_defaults() |> is_list()
    assert PlaceholderTrailingEllipsis.param_names() |> is_list()
  end

  test "flags placeholder attributes ending in ... or unicode ellipsis" do
    ~S'''
    defmodule SampleLive do
      def render(assigns) do
        ~H"""
        <.input field={@form[:q]} placeholder="Search..." />
        <.input field={@form[:email]} placeholder="Enter email…" />
        <.input field={@form[:note]} placeholder={"Add a note..."} />
        """
      end
    end
    '''
    |> to_source_file()
    |> run_check(PlaceholderTrailingEllipsis)
    |> assert_issues(fn issues ->
      assert Enum.map(issues, &{&1.trigger, &1.line_no}) == [
               {"Search...", 4},
               {"Enter email…", 5},
               {"Add a note...", 6}
             ]
    end)
  end

  test "allows plain placeholders, dynamic expressions, and other attributes" do
    ~S'''
    defmodule SampleLive do
      def render(assigns) do
        ~H"""
        <.input field={@form[:q]} placeholder="Search" />
        <.input field={@form[:email]} placeholder="you@example.com" />
        <.input field={@form[:hint]} placeholder={@hint} />
        <.input field={@form[:other]} data-placeholder="Loading..." />
        """
      end
    end
    '''
    |> to_source_file()
    |> run_check(PlaceholderTrailingEllipsis)
    |> refute_issues()
  end
end
