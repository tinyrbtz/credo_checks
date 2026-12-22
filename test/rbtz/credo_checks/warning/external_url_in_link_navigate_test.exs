defmodule Rbtz.CredoChecks.Warning.ExternalUrlInLinkNavigateTest do
  use Credo.Test.Case, async: true

  alias Rbtz.CredoChecks.Warning.ExternalUrlInLinkNavigate

  test "exposes metadata from `use Credo.Check`" do
    assert ExternalUrlInLinkNavigate.id() |> is_binary()
    assert ExternalUrlInLinkNavigate.category() == :warning
    assert ExternalUrlInLinkNavigate.base_priority() == :high
    assert ExternalUrlInLinkNavigate.explanations()[:check] |> is_binary()
    assert ExternalUrlInLinkNavigate.param_defaults() |> is_list()
    assert ExternalUrlInLinkNavigate.param_names() |> is_list()
  end

  test "flags external http(s):// URLs in <.link navigate=...> and patch=..." do
    ~S'''
    defmodule SampleLive do
      def render(assigns) do
        ~H"""
        <.link navigate="https://example.com/docs">Docs</.link>
        <.link
          class={if @active, do: "font-bold"}
          navigate={"https://example.com/#{@slug}"}
        >
          Dynamic
        </.link>
        <.link patch="http://example.com">Old</.link>
        <Phoenix.Component.link navigate='https://example.com'>Qualified</Phoenix.Component.link>
        """
      end
    end
    '''
    |> to_source_file()
    |> run_check(ExternalUrlInLinkNavigate)
    |> assert_issues(fn issues ->
      assert Enum.map(issues, &{&1.trigger, &1.line_no}) == [
               {"navigate", 4},
               {"navigate", 5},
               {"patch", 11},
               {"navigate", 12}
             ]
    end)
  end

  test "allows href for external URLs, internal navigate/patch, and other components" do
    ~S'''
    defmodule SampleLive do
      def render(assigns) do
        ~H"""
        <.link href="https://example.com/docs">Docs</.link>
        <.link navigate={~p"/docs"}>Internal</.link>
        <.link patch={~p"/docs?page=2"}>Next</.link>
        <.link navigate="/docs">Raw internal</.link>
        <.link data-navigate="https://example.com" href={~p"/"}>Data attr</.link>
        <.card navigate="https://example.com">Custom component</.card>
        """
      end
    end
    '''
    |> to_source_file()
    |> run_check(ExternalUrlInLinkNavigate)
    |> refute_issues()
  end
end
