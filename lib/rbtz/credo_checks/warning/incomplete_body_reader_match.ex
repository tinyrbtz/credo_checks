defmodule Rbtz.CredoChecks.Warning.IncompleteBodyReaderMatch do
  use Credo.Check,
    id: "RBTZ0095",
    base_priority: :high,
    category: :warning,
    explanations: [
      check: """
      Forbids matching `Plug.Conn.read_body/1,2` directly against
      `{:ok, _, _} = ...`.

      `Plug.Conn.read_body/2` returns `{:more, partial_body, conn}` whenever
      a request body exceeds the configured `:length` chunk size (8 MB by
      default), and `{:error, reason}` on transport errors. Matching only
      `{:ok, body, conn} = ...` raises `MatchError` on larger bodies and
      breaks custom `Plug.Parsers` `:body_reader` loops.

      Handle `{:ok, body, conn}`, `{:more, partial, conn}`, and
      `{:error, reason}` explicitly with `case`. Test files are skipped.

      # Bad

          def read_body(conn, opts) do
            {:ok, body, conn} = Plug.Conn.read_body(conn, opts)
            {:ok, body, Plug.Conn.assign(conn, :raw_body, body)}
          end

      # Good

          def read_body(conn, opts) do
            case Plug.Conn.read_body(conn, opts) do
              {:ok, body, conn} ->
                {:ok, body, Plug.Conn.assign(conn, :raw_body, body)}

              {:more, partial, conn} ->
                {:more, partial, Plug.Conn.assign(conn, :raw_body, partial)}

              {:error, reason} ->
                {:error, reason}
            end
          end
      """
    ]

  alias Rbtz.CredoChecks.TestSource

  @doc false
  @impl Credo.Check
  def run(%SourceFile{} = source_file, params) do
    if TestSource.test_file?(source_file.filename) do
      []
    else
      ctx = Context.build(source_file, params, __MODULE__)
      result = Credo.Code.prewalk(source_file, &walk/2, ctx)
      Enum.reverse(result.issues)
    end
  end

  defp walk({:=, meta, [{:{}, _, [:ok, _, _]}, rhs]} = ast, ctx) do
    if read_body_call?(rhs) do
      {ast, put_issue(ctx, issue_for(ctx, meta))}
    else
      {ast, ctx}
    end
  end

  defp walk(ast, ctx), do: {ast, ctx}

  defp read_body_call?({:|>, _, [_lhs, {callee, _, args}]}) when length(args) <= 1 do
    read_body_callee?(callee)
  end

  defp read_body_call?({callee, _, args}) when length(args) in [1, 2] do
    read_body_callee?(callee)
  end

  defp read_body_call?(_ast), do: false

  defp read_body_callee?(:read_body), do: true

  defp read_body_callee?({:., _, [{:__aliases__, _, parts}, :read_body]}) do
    parts == [:Plug, :Conn] or parts == [:Conn]
  end

  defp read_body_callee?(_callee), do: false

  defp issue_for(ctx, meta) do
    format_issue(ctx,
      message:
        "`Plug.Conn.read_body/2` can return `{:more, partial, conn}` or `{:error, reason}` — " <>
          "handle all return shapes with `case` instead of `{:ok, _, _} = ...`.",
      trigger: "read_body",
      line_no: meta[:line]
    )
  end
end
