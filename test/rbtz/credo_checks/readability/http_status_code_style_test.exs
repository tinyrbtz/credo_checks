defmodule Rbtz.CredoChecks.Readability.HttpStatusCodeStyleTest do
  use Credo.Test.Case, async: true

  alias Rbtz.CredoChecks.Readability.HttpStatusCodeStyle

  @lib_file "lib/my_app_web/controllers/page_controller.ex"
  @test_file "test/my_app_web/controllers/page_controller_test.exs"

  test "exposes metadata from `use Credo.Check`" do
    assert HttpStatusCodeStyle.id() |> is_binary()
    assert HttpStatusCodeStyle.category() |> is_atom()
    assert HttpStatusCodeStyle.base_priority() |> is_atom()
    assert HttpStatusCodeStyle.explanations()[:check] |> is_binary()
    assert HttpStatusCodeStyle.param_defaults() |> is_list()
    assert HttpStatusCodeStyle.param_names() |> is_list()
  end

  describe "outside test files" do
    test "flags `put_status(conn, 404)` piped" do
      """
      defmodule MyController do
        def show(conn, _) do
          conn |> put_status(404)
        end
      end
      """
      |> to_source_file(@lib_file)
      |> run_check(HttpStatusCodeStyle)
      |> assert_issue(fn issue ->
        assert issue.message =~ "atom status code instead of `404` in `put_status`"
      end)
    end

    test "flags `send_resp(conn, 200, body)`" do
      """
      defmodule MyController do
        def show(conn, body) do
          send_resp(conn, 200, body)
        end
      end
      """
      |> to_source_file(@lib_file)
      |> run_check(HttpStatusCodeStyle)
      |> assert_issue()
    end

    test "flags piped `send_resp` with multiple explicit args" do
      """
      defmodule MyController do
        def show(conn, body) do
          conn |> send_resp(200, body)
        end
      end
      """
      |> to_source_file(@lib_file)
      |> run_check(HttpStatusCodeStyle)
      |> assert_issue()
    end

    test "flags `Plug.Conn.resp(conn, 500, msg)`" do
      """
      defmodule MyController do
        def show(conn, msg) do
          Plug.Conn.resp(conn, 500, msg)
        end
      end
      """
      |> to_source_file(@lib_file)
      |> run_check(HttpStatusCodeStyle)
      |> assert_issue()
    end

    test "does not flag atom status codes" do
      """
      defmodule MyController do
        def show(conn, body) do
          conn |> put_status(:not_found)
          send_resp(conn, :ok, body)
        end
      end
      """
      |> to_source_file(@lib_file)
      |> run_check(HttpStatusCodeStyle)
      |> refute_issues()
    end

    test "does not flag integers outside the HTTP range" do
      """
      defmodule M do
        def go, do: send_resp(:conn, 99, "")
      end
      """
      |> to_source_file(@lib_file)
      |> run_check(HttpStatusCodeStyle)
      |> refute_issues()
    end
  end

  describe "in test files" do
    test "flags `json_response(conn, :ok)`" do
      """
      defmodule MyControllerTest do
        test "status" do
          assert json_response(conn, :ok) == %{}
        end
      end
      """
      |> to_source_file(@test_file)
      |> run_check(HttpStatusCodeStyle)
      |> assert_issue(fn issue ->
        assert issue.message =~ "integer status code instead of `:ok` in `json_response`"
      end)
    end

    test "flags piped `html_response(:ok)`" do
      """
      defmodule MyControllerTest do
        test "status" do
          conn
          |> get("/")
          |> html_response(:ok)
        end
      end
      """
      |> to_source_file(@test_file)
      |> run_check(HttpStatusCodeStyle)
      |> assert_issue()
    end

    test "flags `response/2` and `redirected_to/2` with atoms" do
      """
      defmodule MyControllerTest do
        test "status" do
          response(conn, :no_content)
          redirected_to(conn, :found)
        end
      end
      """
      |> to_source_file(@test_file)
      |> run_check(HttpStatusCodeStyle)
      |> assert_issues(fn issues -> assert length(issues) == 2 end)
    end

    test "flags `assert_error_sent :not_found, fun`" do
      """
      defmodule MyControllerTest do
        test "missing" do
          assert_error_sent :not_found, fn -> get(conn, "/missing") end
        end
      end
      """
      |> to_source_file(@test_file)
      |> run_check(HttpStatusCodeStyle)
      |> assert_issue()
    end

    test "flags atoms in stubbed responses under test/support" do
      """
      defmodule MyApp.Stubs do
        def not_found(conn), do: Plug.Conn.send_resp(conn, :not_found, "")
      end
      """
      |> to_source_file("test/support/stubs.ex")
      |> run_check(HttpStatusCodeStyle)
      |> assert_issue()
    end

    test "does not flag integer status codes" do
      """
      defmodule MyControllerTest do
        test "status" do
          assert json_response(conn, 200) == %{}
          assert redirected_to(conn, 302) == "/"
          assert_error_sent 404, fn -> get(conn, "/missing") end
          Plug.Conn.send_resp(conn, 500, "")
        end
      end
      """
      |> to_source_file(@test_file)
      |> run_check(HttpStatusCodeStyle)
      |> refute_issues()
    end

    test "does not flag variables, booleans or nil" do
      """
      defmodule MyControllerTest do
        test "status" do
          json_response(conn, status)
          json_response(conn, nil)
          json_response(conn, true)
        end
      end
      """
      |> to_source_file(@test_file)
      |> run_check(HttpStatusCodeStyle)
      |> refute_issues()
    end
  end

  test "does not flag `redirected_to(conn)` with no status arg" do
    """
    defmodule MyControllerTest do
      test "redirect" do
        redirected_to(conn)
      end
    end
    """
    |> to_source_file(@test_file)
    |> run_check(HttpStatusCodeStyle)
    |> refute_issues()
  end

  test "does not flag a piped call with no status arg" do
    """
    defmodule MyControllerTest do
      test "error" do
        fun |> assert_error_sent()
      end
    end
    """
    |> to_source_file(@test_file)
    |> run_check(HttpStatusCodeStyle)
    |> refute_issues()
  end

  test "walks past anonymous function calls without flagging them" do
    """
    defmodule M do
      def go(f, conn) do
        f.(conn, 200)
      end
    end
    """
    |> to_source_file(@lib_file)
    |> run_check(HttpStatusCodeStyle)
    |> refute_issues()
  end

  test "returns no issues when source cannot be parsed" do
    src = Credo.SourceFile.parse("defmodule X do", "lib/x.ex")
    assert HttpStatusCodeStyle.run(src, []) == []
  end
end
