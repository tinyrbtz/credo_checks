defmodule Rbtz.CredoChecks.Warning.DoubleEncodeInVerifiedRoute do
  use Credo.Check,
    id: "RBTZ0099",
    base_priority: :high,
    category: :warning,
    explanations: [
      check: """
      Forbids calling `URI.encode/1,2`, `URI.encode_www_form/1`, or
      `URI.encode_query/1,2` inside a Phoenix verified route (`~p"..."`).

      Phoenix's `~p` sigil automatically URL-encodes interpolated path
      segments and query parameter values. Calling `URI.encode*` inside `~p`
      double-encodes the value (for example turning `%20` into `%2520` and
      `%2F` into `%252F`). Pass the raw value directly to `~p`.

      Both Elixir code and HEEx templates (`~H`, `embed_templates`, and
      colocated `.html.heex` files) are checked.

      # Bad

          ~p"/items/\#{URI.encode_www_form(slug)}"
          ~p"/search?q=\#{URI.encode(query)}"

      # Good

          ~p"/items/\#{slug}"
          ~p"/search?\#{[q: query]}"
      """
    ]

  alias Rbtz.CredoChecks.HeexSource

  @encode_funs [:encode, :encode_www_form, :encode_query]
  @delimiters %{?" => ?", ?' => ?', ?( => ?), ?[ => ?], ?/ => ?/, ?| => ?|}

  @doc false
  @impl Credo.Check
  def run(%SourceFile{} = source_file, params) do
    ctx = Context.build(source_file, params, __MODULE__)
    ctx = Credo.Code.prewalk(source_file, &walk/2, ctx)

    source_file
    |> HeexSource.templates()
    |> Enum.reduce(ctx, &scan_template/2)
    |> Map.fetch!(:issues)
    |> Enum.sort_by(& &1.line_no)
  end

  defp walk({:sigil_p, meta, _args} = ast, ctx) do
    {nil, check_sigil_p(ast, meta[:line], ctx)}
  end

  defp walk(ast, ctx), do: {ast, ctx}

  defp check_sigil_p(sigil_ast, default_line, ctx) do
    {_ast, ctx} =
      Macro.prewalk(sigil_ast, ctx, fn
        {{:., _, [{:__aliases__, _, [:URI]}, fun]}, meta, _args} = node, acc
        when fun in @encode_funs ->
          line_no = default_line || meta[:line]
          {node, put_issue(acc, issue_for(acc, fun, line_no))}

        node, acc ->
          {node, acc}
      end)

    ctx
  end

  defp scan_template({heex, line_fn}, ctx) do
    if String.contains?(heex, "~p") and String.contains?(heex, "URI.encode") do
      heex
      |> :binary.matches("~p")
      |> Enum.reduce(ctx, &check_heex_sigil(heex, line_fn, &1, &2))
    else
      ctx
    end
  end

  defp check_heex_sigil(heex, line_fn, {start, 2}, ctx) do
    rest = binary_part(heex, start + 2, byte_size(heex) - start - 2)

    with {:ok, sigil_source} <- capture_sigil_p(rest),
         {:ok, ast} <- Code.string_to_quoted(sigil_source) do
      line_no = heex |> binary_part(0, start) |> HeexSource.count_newlines() |> line_fn.()
      check_sigil_p(ast, line_no, ctx)
    else
      _ -> ctx
    end
  end

  defp capture_sigil_p(<<delim, rest::binary>>) do
    with {:ok, close} <- Map.fetch(@delimiters, delim),
         {:ok, body} <- capture_sigil_body(rest, close, []) do
      {:ok, IO.iodata_to_binary(["~p", delim, body, close])}
    end
  end

  defp capture_sigil_p(<<>>), do: :error

  defp capture_sigil_body(<<?\\, c, rest::binary>>, close, acc) do
    capture_sigil_body(rest, close, [c, ?\\ | acc])
  end

  defp capture_sigil_body(<<?#, ?{, rest::binary>>, close, acc) do
    case HeexSource.capture_interpolation(rest) do
      {:ok, inner} ->
        skip = byte_size(inner) + 1
        after_interp = binary_part(rest, skip, byte_size(rest) - skip)
        capture_sigil_body(after_interp, close, [?}, inner, ?{, ?# | acc])

      :unterminated ->
        :error
    end
  end

  defp capture_sigil_body(<<c, _rest::binary>>, close, acc) when c == close do
    {:ok, Enum.reverse(acc)}
  end

  defp capture_sigil_body(<<c, rest::binary>>, close, acc) do
    capture_sigil_body(rest, close, [c | acc])
  end

  defp capture_sigil_body(<<>>, _close, _acc), do: :error

  defp issue_for(ctx, fun, line_no) do
    format_issue(ctx,
      message:
        "`~p` already URL-encodes interpolated segments and query values — calling " <>
          "`URI.#{fun}` inside `~p` double-encodes the value.",
      trigger: "URI.#{fun}",
      line_no: line_no
    )
  end
end
