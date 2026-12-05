defmodule Rbtz.CredoChecks.Warning.UnhandledLiveViewEventTest do
  use Credo.Test.Case, async: true

  alias Rbtz.CredoChecks.Warning.UnhandledLiveViewEvent

  test "exposes metadata from `use Credo.Check`" do
    assert UnhandledLiveViewEvent.id() |> is_binary()
    assert UnhandledLiveViewEvent.category() |> is_atom()
    assert UnhandledLiveViewEvent.base_priority() |> is_atom()
    assert UnhandledLiveViewEvent.explanations()[:check] |> is_binary()
    assert UnhandledLiveViewEvent.param_defaults() |> is_list()
    assert UnhandledLiveViewEvent.param_names() |> is_list()
  end

  defp run(source) do
    source
    |> to_source_file()
    |> run_check(UnhandledLiveViewEvent)
  end

  test "flags a LiveView event with no `handle_event/3` clause" do
    ~S'''
    defmodule MyAppWeb.CartLive do
      use MyAppWeb, :live_view

      def render(assigns) do
        ~H"""
        <.button phx-click="save">Save</.button>
        <.button phx-click="clear">Clear</.button>
        """
      end

      def handle_event("save", _params, socket), do: {:noreply, socket}
    end
    '''
    |> run()
    |> assert_issue(fn issue ->
      assert issue.line_no == 7
      assert issue.trigger == "clear"
      assert issue.message =~ ~s|`handle_event("clear", ...)`|
    end)
  end

  test "flags every event attribute and `JS.push`, in multi-line tags" do
    ~S'''
    defmodule MyAppWeb.CartLive do
      use Phoenix.LiveView

      def render(assigns) do
        ~H"""
        <.form
          for={@form}
          phx-change="validate"
          phx-submit="checkout"
        >
          <input phx-blur="touch" phx-keydown="key" />
        </.form>
        <div phx-window-keyup="shortcut" phx-click-away="close"></div>
        <.button phx-click={JS.hide("#cart") |> JS.push("hide", value: %{id: @id})}>Hide</.button>
        <.link phx-click={JS.push(JS.focus(), "focus")}>x</.link>
        """
      end

      def handle_event(event, _params, socket) when event == "never", do: {:noreply, socket}
    end
    '''
    |> run()
    |> refute_issues()

    ~S'''
    defmodule MyAppWeb.CartLive do
      use Phoenix.LiveView

      def render(assigns) do
        ~H"""
        <.form
          for={@form}
          phx-change="validate"
          phx-submit="checkout"
        >
          <input phx-blur="touch" phx-keydown="key" />
        </.form>
        <div phx-window-keyup="shortcut" phx-click-away="close"></div>
        <.button phx-click={JS.hide("#cart") |> JS.push("hide", value: %{id: @id})}>Hide</.button>
        <.link phx-click={JS.push(JS.focus(), "focus")}>x</.link>
        """
      end
    end
    '''
    |> run()
    |> assert_issues(fn issues ->
      assert issues |> Enum.map(& &1.trigger) |> Enum.sort() ==
               ~w(checkout close focus hide key shortcut touch validate)

      assert issues |> Enum.map(& &1.line_no) |> Enum.min() == 6
    end)
  end

  test "flags component events targeted at `@myself` that the component doesn't handle" do
    ~S'''
    defmodule MyAppWeb.CartComponent do
      use MyAppWeb, :live_component

      def render(assigns) do
        ~H"""
        <div>
          <.button phx-click="add" phx-target={@myself}>Add</.button>
          <.button phx-click={JS.push("remove", target: @myself)}>Remove</.button>
          <.button phx-click="parent_event">Up</.button>
        </div>
        """
      end

      def handle_event("add", _params, socket), do: {:noreply, socket}
    end
    '''
    |> run()
    |> assert_issue(fn issue -> assert issue.trigger == "remove" end)
  end

  test "does not flag handled events, targeted LiveView events, dynamic names, hooks, or components" do
    ~S'''
    defmodule MyAppWeb.CartLive do
      use MyAppWeb, :live_view

      def render(assigns) do
        ~H"""
        <!-- phx-click="commented" -->
        <.button phx-click="save" class={if @busy, do: "a > b", else: "c"}>Save</.button>
        <.button phx-click="other" phx-target="#elsewhere">Other</.button>
        <.button phx-click={@event}>Dynamic</.button>
        <.button phx-click={JS.push("sent", target: @target)}>Sent</.button>
        <p>Use phx-click="text" in docs</p>
        """
      end

      def handle_event("save", _params, socket), do: {:noreply, socket}
    end
    '''
    |> run()
    |> refute_issues()

    ~S'''
    defmodule MyAppWeb.HookedLive do
      use MyAppWeb, :live_view

      def mount(_params, _session, socket) do
        {:ok, attach_hook(socket, :events, :handle_event, fn _event, _params, socket -> {:cont, socket} end)}
      end

      def render(assigns), do: ~H"<.button phx-click=\"hooked\">Go</.button>"
    end
    '''
    |> run()
    |> refute_issues()

    ~S'''
    defmodule MyAppWeb.CoreComponents do
      use Phoenix.Component

      def confirm(assigns), do: ~H"<.button phx-click=\"confirm\">OK</.button>"
    end
    '''
    |> run()
    |> refute_issues()
  end

  test "reads events past EEx tags, body expressions, spread and boolean attributes" do
    ~S'''
    defmodule MyAppWeb.CartComponent do
      use Phoenix.LiveComponent

      def render(assigns) do
        ~H"""
        <div>
          <%= if @open do %>
            <p>{if @count < 1, do: "none"}</p>
            <.button {@rest} disabled phx-click={JS.push(@event)} class={"x" <>}>{@label}</.button>
            <.button phx-click="add" phx-target={@myself}>Add</.button>
          <% end %>
        </div>
        """
      end
    end
    '''
    |> run()
    |> assert_issue(fn issue ->
      assert issue.trigger == "add"
      assert issue.line_no == 10
    end)
  end

  test "stops at unterminated tags" do
    ~S'''
    defmodule MyAppWeb.CartLive do
      use MyAppWeb, :live_view

      def a(assigns), do: ~H"<.button phx-click=\"one\" class={@x"
      def b(assigns), do: ~H"<.button phx-click=\"two\" title=\"x"
      def c(assigns), do: ~H"<.button phx-click=\"three\""
      def d(assigns), do: ~H"<p>{@x</p>"
      def e(assigns), do: ~H"<.button phx-click=\"four\" {@rest"
      def f(assigns), do: ~H"<!-- open"
    end
    '''
    |> run()
    |> refute_issues()
  end
end
