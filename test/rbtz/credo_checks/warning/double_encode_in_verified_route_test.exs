defmodule Rbtz.CredoChecks.Warning.DoubleEncodeInVerifiedRouteTest do
  use Credo.Test.Case, async: true

  alias Rbtz.CredoChecks.Warning.DoubleEncodeInVerifiedRoute

  test "exposes metadata from `use Credo.Check`" do
    assert DoubleEncodeInVerifiedRoute.id() |> is_binary()
    assert DoubleEncodeInVerifiedRoute.category() == :warning
    assert DoubleEncodeInVerifiedRoute.base_priority() == :high
    assert DoubleEncodeInVerifiedRoute.explanations()[:check] |> is_binary()
    assert DoubleEncodeInVerifiedRoute.param_defaults() |> is_list()
    assert DoubleEncodeInVerifiedRoute.param_names() |> is_list()
  end

  test "flags URI.encode, URI.encode_www_form, and URI.encode_query inside ~p" do
    ~S'''
    defmodule Sample do
      def paths(slug, query, params) do
        a = ~p"/items/#{URI.encode_www_form(slug)}"
        b = ~p"/search?q=#{query |> URI.encode()}"
        c = ~p"/filter?#{URI.encode_query(params)}"
        {a, b, c}
      end
    end
    '''
    |> to_source_file()
    |> run_check(DoubleEncodeInVerifiedRoute)
    |> assert_issues(fn issues ->
      assert Enum.map(issues, &{&1.trigger, &1.line_no}) == [
               {"URI.encode_www_form", 3},
               {"URI.encode", 4},
               {"URI.encode_query", 5}
             ]
    end)
  end

  test "flags URI.encode* inside ~p within HEEx templates" do
    ~S'''
    defmodule SampleLive do
      def render(assigns) do
        ~H"""
        <.link navigate={~p"/items/#{URI.encode_www_form(@slug || "default")}"}>Item</.link>
        <.link href={~p"/a\/b/#{URI.encode(@name)}"}>Other</.link>
        <p>~p not a sigil</p>
        """
      end
    end
    '''
    |> to_source_file()
    |> run_check(DoubleEncodeInVerifiedRoute)
    |> assert_issues(fn issues ->
      assert Enum.map(issues, &{&1.trigger, &1.line_no}) == [
               {"URI.encode_www_form", 4},
               {"URI.encode", 5}
             ]
    end)
  end

  test "handles malformed or unterminated ~p in HEEx without crashing" do
    ~S'''
    defmodule SampleLive do
      def a(assigns), do: ~H"<p>~p\"/unterminated/#{URI.encode(@x)}</p>"
      def b(assigns), do: ~H"<p>~p\"/unclosed/#{URI.encode(@x)</p>"
      def c(assigns), do: ~H"<p>URI.encode(@x) ~p"
    end
    '''
    |> to_source_file()
    |> run_check(DoubleEncodeInVerifiedRoute)
    |> refute_issues()
  end

  test "allows raw ~p interpolations and URI.encode outside ~p" do
    ~S'''
    defmodule Sample do
      def build(slug, query) do
        encoded = URI.encode_www_form(query)
        path = ~p"/items/#{slug}?#{[q: query]}"
        parsed = ~p"/items/#{URI.parse(slug).path}"
        {encoded, path, parsed}
      end

      def render(assigns) do
        ~H"""
        <.link navigate={~p"/items/#{@slug}"}>Item</.link>
        """
      end
    end
    '''
    |> to_source_file()
    |> run_check(DoubleEncodeInVerifiedRoute)
    |> refute_issues()
  end
end
