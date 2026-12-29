defmodule Rbtz.CredoChecks.Warning.LiveViewFormCanBeRehydratedTest do
  use Credo.Test.Case, async: true

  alias Rbtz.CredoChecks.Warning.LiveViewFormCanBeRehydrated

  test "exposes metadata from `use Credo.Check`" do
    assert LiveViewFormCanBeRehydrated.id() |> is_binary()
    assert LiveViewFormCanBeRehydrated.category() |> is_atom()
    assert LiveViewFormCanBeRehydrated.base_priority() |> is_atom()
    assert LiveViewFormCanBeRehydrated.explanations()[:check] |> is_binary()
    assert LiveViewFormCanBeRehydrated.param_defaults() |> is_list()
    assert LiveViewFormCanBeRehydrated.param_names() |> is_list()
  end

  test "flags `<.form phx-submit>` missing both id and phx-change" do
    ~S'''
    defmodule MyLive do
      def render(assigns) do
        ~H"""
        <.form for={@form} phx-submit="save">
          <.input field={@form[:name]} />
        </.form>
        """
      end
    end
    '''
    |> to_source_file()
    |> run_check(LiveViewFormCanBeRehydrated)
    |> assert_issue()
  end

  test "flags `<form phx-submit>` missing phx-change" do
    ~S'''
    defmodule MyLive do
      def render(assigns) do
        ~H"""
        <form id="login" phx-submit="save">
          <input name="email" />
        </form>
        """
      end
    end
    '''
    |> to_source_file()
    |> run_check(LiveViewFormCanBeRehydrated)
    |> assert_issue()
  end

  test "flags multi-line form missing attrs" do
    ~S'''
    defmodule MyLive do
      def render(assigns) do
        ~H"""
        <.form
          for={@form}
          phx-submit="save"
        >
          <.input field={@form[:name]} />
        </.form>
        """
      end
    end
    '''
    |> to_source_file()
    |> run_check(LiveViewFormCanBeRehydrated)
    |> assert_issue()
  end

  test "does not flag a fully-attributed form" do
    ~S'''
    defmodule MyLive do
      def render(assigns) do
        ~H"""
        <.form for={@form} id="profile" phx-submit="save" phx-change="validate">
          <.input field={@form[:name]} />
        </.form>
        """
      end
    end
    '''
    |> to_source_file()
    |> run_check(LiveViewFormCanBeRehydrated)
    |> refute_issues()
  end

  test "does not flag a form without phx-submit" do
    ~S'''
    defmodule MyLive do
      def render(assigns) do
        ~H"""
        <.form for={@form}>
          <.input field={@form[:name]} />
        </.form>
        """
      end
    end
    '''
    |> to_source_file()
    |> run_check(LiveViewFormCanBeRehydrated)
    |> refute_issues()
  end

  test "does not flag templates without forms" do
    ~S'''
    defmodule MyLive do
      def render(assigns) do
        ~H"""
        <div>
          <p>Hello</p>
        </div>
        """
      end
    end
    '''
    |> to_source_file()
    |> run_check(LiveViewFormCanBeRehydrated)
    |> refute_issues()
  end

  test "does not flag a form whose only phx-* attribute is phx-change" do
    ~S'''
    defmodule MyLive do
      def render(assigns) do
        ~H"""
        <.form for={@form} phx-change="validate">
          <.input field={@form[:name]} />
        </.form>
        """
      end
    end
    '''
    |> to_source_file()
    |> run_check(LiveViewFormCanBeRehydrated)
    |> refute_issues()
  end

  test "flags an inner form that is missing attrs (nested forms are each inspected)" do
    # Nested forms are invalid HTML but the check should still evaluate both
    # openings and flag the one missing attributes.
    ~S'''
    defmodule MyLive do
      def render(assigns) do
        ~H"""
        <.form for={@outer} id="outer" phx-submit="save_outer" phx-change="validate_outer">
          <.form for={@inner} phx-submit="save_inner">
            <.input field={@inner[:name]} />
          </.form>
        </.form>
        """
      end
    end
    '''
    |> to_source_file()
    |> run_check(LiveViewFormCanBeRehydrated)
    |> assert_issue()
  end

  test "does not flag forms outside ~H sigils" do
    ~S'''
    defmodule MyHelper do
      def html_string do
        "<form phx-submit=\"save\"><input /></form>"
      end
    end
    '''
    |> to_source_file()
    |> run_check(LiveViewFormCanBeRehydrated)
    |> refute_issues()
  end

  test "returns no issues when source cannot be parsed" do
    src = Credo.SourceFile.parse("defmodule X do", "lib/x.ex")
    assert LiveViewFormCanBeRehydrated.run(src, []) == []
  end

  describe "with `phx_change_optional_in`" do
    test "does not flag a form missing phx-change inside a listed component" do
      ~S'''
      defmodule MyLive do
        def render(assigns) do
          ~H"""
          <.dialog id="rename-dialog">
            <:title>Rename</:title>
            <form id="rename" phx-submit="rename">
              <input name="name" />
            </form>
          </.dialog>
          """
        end
      end
      '''
      |> to_source_file()
      |> run_check(LiveViewFormCanBeRehydrated, phx_change_optional_in: [".dialog", ".sheet"])
      |> refute_issues()
    end

    test "still flags a form missing id inside a listed component" do
      ~S'''
      defmodule MyLive do
        def render(assigns) do
          ~H"""
          <.dialog id="rename-dialog">
            <form phx-submit="rename">
              <input name="name" />
            </form>
          </.dialog>
          """
        end
      end
      '''
      |> to_source_file()
      |> run_check(LiveViewFormCanBeRehydrated, phx_change_optional_in: [".dialog"])
      |> assert_issue(fn issue ->
        assert issue.message =~ "missing `id`"
        assert issue.trigger == "<form"
        assert issue.line_no == 5
      end)
    end

    test "still flags forms before and after a listed component" do
      ~S'''
      defmodule MyLive do
        def render(assigns) do
          ~H"""
          <form id="before" phx-submit="save"><input name="name" /></form>
          <.dialog id="outer"><.dialog id="inner">Hi</.dialog><form id="in" phx-submit="save" /></.dialog>
          <form id="after" phx-submit="save"><input name="name" /></form>
          """
        end
      end
      '''
      |> to_source_file()
      |> run_check(LiveViewFormCanBeRehydrated, phx_change_optional_in: [".dialog"])
      |> assert_issues(fn issues ->
        assert issues |> Enum.map(& &1.line_no) |> Enum.sort() == [4, 6]
      end)
    end

    test "still flags a form after a self-closing listed component" do
      ~S'''
      defmodule MyLive do
        def render(assigns) do
          ~H"""
          <.dialog
            id="rename-dialog"
          />
          <form id="rename" phx-submit="rename"><input name="name" /></form>
          """
        end
      end
      '''
      |> to_source_file()
      |> run_check(LiveViewFormCanBeRehydrated, phx_change_optional_in: [".dialog"])
      |> assert_issue()
    end

    test "still flags a form inside a component whose name only starts like a listed one" do
      ~S'''
      defmodule MyLive do
        def render(assigns) do
          ~H"""
          <.dialog_footer>
            <form id="rename" phx-submit="rename"><input name="name" /></form>
          </.dialog_footer>
          """
        end
      end
      '''
      |> to_source_file()
      |> run_check(LiveViewFormCanBeRehydrated, phx_change_optional_in: [".dialog"])
      |> assert_issue()
    end
  end

  describe "embed_templates" do
    @tmp Path.join(System.tmp_dir!(), "live_view_form_rehydrate_test")

    setup do
      File.rm_rf!(@tmp)
      File.mkdir_p!(@tmp)

      on_exit(fn -> File.rm_rf!(@tmp) end)

      :ok
    end

    test "flags a form in an embedded template missing phx-change" do
      @tmp
      |> Path.join("show.html.heex")
      |> File.write!(~S'''
      <form id="login" phx-submit="save">
        <input name="email" />
      </form>
      ''')

      src =
        Credo.SourceFile.parse(
          """
          defmodule MyLive do
            use Phoenix.Component
            embed_templates "*"
          end
          """,
          Path.join(@tmp, "my_live.ex")
        )

      issues = LiveViewFormCanBeRehydrated.run(src, [])
      assert length(issues) == 1
    end

    test "ignores embedded templates that cannot be read" do
      path = Path.join(@tmp, "bad.html.heex")
      File.write!(path, ~s(<form phx-submit="save"></form>))
      File.chmod!(path, 0o000)

      src =
        Credo.SourceFile.parse(
          """
          defmodule MyLive do
            use Phoenix.Component
            embed_templates "bad"
          end
          """,
          Path.join(@tmp, "my_live.ex")
        )

      assert LiveViewFormCanBeRehydrated.run(src, []) == []
    after
      path = Path.join(@tmp, "bad.html.heex")
      if File.exists?(path), do: File.chmod!(path, 0o644)
    end
  end
end
