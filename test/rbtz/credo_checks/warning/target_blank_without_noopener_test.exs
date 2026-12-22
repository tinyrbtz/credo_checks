defmodule Rbtz.CredoChecks.Warning.TargetBlankWithoutNoopenerTest do
  use Credo.Test.Case, async: true

  alias Rbtz.CredoChecks.Warning.TargetBlankWithoutNoopener

  test "exposes metadata from `use Credo.Check`" do
    assert TargetBlankWithoutNoopener.id() |> is_binary()
    assert TargetBlankWithoutNoopener.category() == :warning
    assert TargetBlankWithoutNoopener.base_priority() == :high
    assert TargetBlankWithoutNoopener.explanations()[:check] |> is_binary()
    assert TargetBlankWithoutNoopener.param_defaults() |> is_list()
    assert TargetBlankWithoutNoopener.param_names() |> is_list()
  end

  test ~s|flags target="_blank" without rel containing noopener| do
    ~S'''
    defmodule SampleLive do
      def render(assigns) do
        ~H"""
        <.link href="https://example.com" target="_blank">Docs</.link>
        <a
          href={@url}
          target="_blank"
          rel="noreferrer"
        >
          External
        </a>
        <.link href={@url} target={"_blank"}>Other</.link>
        """
      end
    end
    '''
    |> to_source_file()
    |> run_check(TargetBlankWithoutNoopener)
    |> assert_issues(fn issues ->
      assert Enum.map(issues, &{&1.trigger, &1.line_no}) == [
               {~s(target="_blank"), 4},
               {~s(target="_blank"), 5},
               {~s(target="_blank"), 12}
             ]
    end)
  end

  test ~s|allows target="_blank" with noopener in rel and ignores other targets| do
    ~S'''
    defmodule SampleLive do
      def render(assigns) do
        ~H"""
        <.link href="https://example.com" target="_blank" rel="noopener noreferrer">Docs</.link>
        <a
          href={@url}
          class={if @count > 0, do: "active"}
          target="_blank"
          rel="noopener"
        >
          External
        </a>
        <.link href={@url} target="_blank" rel={"noopener noreferrer"}>Dynamic</.link>
        <.link href={@url} target="_self">Same tab</.link>
        <div data-target="_blank">Not a link target</div>
        """
      end
    end
    '''
    |> to_source_file()
    |> run_check(TargetBlankWithoutNoopener)
    |> refute_issues()
  end
end
