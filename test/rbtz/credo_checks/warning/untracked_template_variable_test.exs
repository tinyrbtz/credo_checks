defmodule Rbtz.CredoChecks.Warning.UntrackedTemplateVariableTest do
  use Credo.Test.Case, async: true

  alias Rbtz.CredoChecks.Warning.UntrackedTemplateVariable

  test "exposes metadata from `use Credo.Check`" do
    assert UntrackedTemplateVariable.id() |> is_binary()
    assert UntrackedTemplateVariable.category() |> is_atom()
    assert UntrackedTemplateVariable.base_priority() |> is_atom()
    assert UntrackedTemplateVariable.explanations()[:check] |> is_binary()
    assert UntrackedTemplateVariable.param_defaults() |> is_list()
    assert UntrackedTemplateVariable.param_names() |> is_list()
  end

  defp run(source) do
    source
    |> to_source_file()
    |> run_check(UntrackedTemplateVariable)
  end

  test "flags a variable assigned in the template" do
    ~S'''
    defmodule MyAppWeb.CartLive do
      use MyAppWeb, :live_view

      def render(assigns) do
        ~H"""
        <h1>Cart</h1>
        <% total = Enum.sum(@prices) %>
        <p>{total}</p>
        """
      end
    end
    '''
    |> run()
    |> assert_issue(fn issue ->
      assert issue.line_no == 7
      assert issue.trigger == "total"
      assert issue.message =~ "`@total`"
    end)
  end

  test "flags bare `assigns` in expressions" do
    ~S'''
    defmodule MyAppWeb.CartLive do
      use MyAppWeb, :live_view

      def render(assigns) do
        ~H"""
        <p>{summary(assigns)}</p>
        <%= if show?(assigns) do %>
          <.cart_row
            {row_attrs(
              assigns
            )}
          />
        <% end %>
        """
      end
    end
    '''
    |> run()
    |> assert_issues(fn issues ->
      assert issues |> Enum.map(& &1.line_no) |> Enum.sort() == [6, 7, 9]
      assert Enum.all?(issues, &(&1.trigger == "assigns"))
    end)
  end

  test "only checks LiveViews and LiveComponents" do
    ~S'''
    defmodule MyAppWeb.CartComponent do
      use Phoenix.LiveComponent

      def render(assigns), do: ~H"<p>{summary(assigns)}</p>"
    end
    '''
    |> run()
    |> assert_issue()

    ~S'''
    defmodule MyAppWeb.PageHTML do
      use MyAppWeb, :html

      def show(assigns), do: ~H"<.sections {assigns} />"
    end
    '''
    |> run()
    |> refute_issues()
  end

  test "does not flag assigns, control flow, comparisons, text, or unterminated tags" do
    ~S'''
    defmodule MyAppWeb.CartLive do
      use MyAppWeb, :live_view

      def render(assigns) do
        ~H"""
        <p>The owner assigns items to carts.</p>
        <p :for={item <- @items} :if={item.qty == 1}>{item.name} {@socket.assigns.id}</p>
        <%= if @total == 0 do %>
          <p>Empty</p>
        <% else %>
          <.button phx-click="clear" assigns-label={@label}>Clear</.button>
        <% end %>
        <% # total = 1 %>
        <%!-- receives assigns from the parent --%>
        <%# total = assigns %>
        <.form for={@form} assigns={nil} />
        """
      end

      def broken(assigns) do
        ~H"""
        <p>{@open
        """
      end

      def unclosed(assigns) do
        ~H"""
        <% if @open do
        """
      end
    end
    '''
    |> run()
    |> refute_issues()
  end
end
