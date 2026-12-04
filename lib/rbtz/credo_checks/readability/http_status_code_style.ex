defmodule Rbtz.CredoChecks.Readability.HttpStatusCodeStyle do
  use Credo.Check,
    id: "RBTZ0009",
    base_priority: :normal,
    category: :readability,
    explanations: [
      check: """
      Enforces the status-code style Phoenix's generators use: atoms in
      application code, integers in tests.

      Controllers set statuses with atoms (`put_status(conn, :not_found)`),
      which read more naturally than three-digit numbers. Tests assert the
      number that goes over the wire (`json_response(conn, 200)`,
      `assert_error_sent 404, fn -> ... end`), so a failing assertion shows the
      same value as the HTTP response.

      The status argument of `send_resp/3`, `put_status/2`, `resp/3`, and the
      `Phoenix.ConnTest` helpers `response/2`, `json_response/2`,
      `html_response/2`, `redirected_to/2` and `assert_error_sent/2` is
      checked, whether called directly or via `|>`, locally or as remote calls.
      Outside test files a literal integer in the 100-599 range is flagged; in
      test files (a `_test.exs` file or any file under a `test/` directory) a
      literal atom is flagged.

      # Bad

          # lib/
          put_status(conn, 404)
          send_resp(conn, 200, body)

          # test/
          assert json_response(conn, :ok)
          assert_error_sent :not_found, fn -> get(conn, "/missing") end

      # Good

          # lib/
          put_status(conn, :not_found)
          send_resp(conn, :ok, body)

          # test/
          assert json_response(conn, 200)
          assert_error_sent 404, fn -> get(conn, "/missing") end
      """
    ]

  alias Rbtz.CredoChecks.TestSource

  @status_arg_index %{
    send_resp: 1,
    put_status: 1,
    resp: 1,
    response: 1,
    json_response: 1,
    html_response: 1,
    redirected_to: 1,
    assert_error_sent: 0
  }

  @doc false
  @impl Credo.Check
  def run(%SourceFile{} = source_file, params) do
    ctx = Context.build(source_file, params, __MODULE__)
    test_file? = TestSource.test_file?(source_file.filename)

    source_file
    |> SourceFile.ast()
    |> walk(ctx, false, test_file?)
    |> Map.fetch!(:issues)
    |> Enum.reverse()
  end

  defp walk({:|>, _meta, [lhs, rhs]}, ctx, _piped?, test_file?) do
    ctx = walk(lhs, ctx, false, test_file?)
    walk(rhs, ctx, true, test_file?)
  end

  defp walk({fname, meta, args}, ctx, piped?, test_file?) when is_atom(fname) and is_list(args) do
    ctx = maybe_flag(ctx, fname, meta, args, piped?, test_file?)
    walk_children(args, ctx, test_file?)
  end

  defp walk({{:., _, [_mod, fname]}, meta, args}, ctx, piped?, test_file?)
       when is_atom(fname) and is_list(args) do
    ctx = maybe_flag(ctx, fname, meta, args, piped?, test_file?)
    walk_children(args, ctx, test_file?)
  end

  defp walk({_a, _meta, args}, ctx, _piped?, test_file?) when is_list(args) do
    walk_children(args, ctx, test_file?)
  end

  defp walk({a, b}, ctx, _piped?, test_file?) do
    ctx = walk(a, ctx, false, test_file?)
    walk(b, ctx, false, test_file?)
  end

  defp walk(list, ctx, _piped?, test_file?) when is_list(list) do
    walk_children(list, ctx, test_file?)
  end

  defp walk(_, ctx, _, _), do: ctx

  defp walk_children(list, ctx, test_file?) do
    Enum.reduce(list, ctx, &walk(&1, &2, false, test_file?))
  end

  defp maybe_flag(ctx, fname, meta, args, piped?, test_file?) do
    with {:ok, index} <- Map.fetch(@status_arg_index, fname),
         pos = if(piped?, do: index - 1, else: index),
         true <- pos >= 0,
         {:ok, status} <- Enum.fetch(args, pos),
         true <- wrong_style?(status, test_file?) do
      put_issue(ctx, issue_for(ctx, fname, status, meta, test_file?))
    else
      _ -> ctx
    end
  end

  defp wrong_style?(status, true), do: is_atom(status) and status not in [nil, true, false]
  defp wrong_style?(status, false), do: is_integer(status) and status in 100..599

  defp issue_for(ctx, fname, status, meta, true) do
    format_issue(ctx,
      message:
        "Use an integer status code instead of `#{inspect(status)}` in `#{fname}` in tests, " <>
          "e.g. `200`, `404`, `422`.",
      trigger: to_string(fname),
      line_no: meta[:line]
    )
  end

  defp issue_for(ctx, fname, status, meta, false) do
    format_issue(ctx,
      message:
        "Use an atom status code instead of `#{status}` in `#{fname}`, " <>
          "e.g. `:ok`, `:not_found`, `:unprocessable_entity`.",
      trigger: to_string(fname),
      line_no: meta[:line]
    )
  end
end
