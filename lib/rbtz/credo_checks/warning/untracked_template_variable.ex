defmodule Rbtz.CredoChecks.Warning.UntrackedTemplateVariable do
  use Credo.Check,
    id: "RBTZ0086",
    base_priority: :high,
    category: :warning,
    explanations: [
      check: ~S"""
      Forbids assigning variables in HEEx templates and using `assigns`
      itself in template expressions.

      LiveView re-renders only the parts of a template whose assigns
      changed. It can't track a variable assigned in the template
      (`<% total = ... %>`) or an expression that receives the whole
      `assigns` map, so everything depending on them re-renders and is
      re-sent on every change. LiveView warns about variables defined
      outside the template, but not about these.

      Only LiveView and LiveComponent modules are checked: controller
      templates render once, so change tracking doesn't apply to them.

      Compute the value before rendering (in the callback, or with
      `assign/3` at the top of a function component) and render the
      assign; pass helpers the specific assigns they need.

      # Bad

          <% total = Enum.sum(@prices) %>
          <p>{total}</p>

          <p>{summary(assigns)}</p>

      # Good

          assigns = assign(assigns, :total, Enum.sum(assigns.prices))

          <p>{@total}</p>

          <p>{summary(@items, @currency)}</p>
      """
    ]

  alias Rbtz.CredoChecks.HeexSource
  alias Rbtz.CredoChecks.LiveViewSource

  @doc false
  @impl Credo.Check
  def run(%SourceFile{} = source_file, params) do
    if source_file |> SourceFile.ast() |> LiveViewSource.kind() do
      ctx = Context.build(source_file, params, __MODULE__)

      source_file
      |> HeexSource.templates()
      |> Enum.reduce(ctx, &scan_template/2)
      |> Map.fetch!(:issues)
      |> Enum.reverse()
    else
      []
    end
  end

  defp scan_template({heex, line_fn}, ctx) do
    heex
    |> expressions(0, [])
    |> Enum.reverse()
    |> Enum.reduce(ctx, fn {kind, offset, code}, ctx ->
      kind
      |> problems(code)
      |> Enum.reduce(ctx, &put_issue(&2, issue_for(ctx, &1, line_fn.(offset))))
    end)
  end

  defp expressions(<<"<%", rest::binary>>, line, acc) do
    case :binary.split(rest, "%>") do
      [code, rest] ->
        expressions(rest, line + newlines(code), [{eex_kind(code), line, code} | acc])

      [_unterminated] ->
        acc
    end
  end

  defp expressions(<<"{", rest::binary>>, line, acc) do
    case HeexSource.capture_interpolation(rest) do
      {:ok, code} ->
        rest = binary_part(rest, byte_size(code) + 1, byte_size(rest) - byte_size(code) - 1)
        expressions(rest, line + newlines(code), [{:output, line, code} | acc])

      :unterminated ->
        acc
    end
  end

  defp expressions(<<"\n", rest::binary>>, line, acc), do: expressions(rest, line + 1, acc)
  defp expressions(<<_, rest::binary>>, line, acc), do: expressions(rest, line, acc)
  defp expressions(<<>>, _line, acc), do: acc

  defp eex_kind("=" <> _code), do: :output
  defp eex_kind("!" <> _code), do: :comment
  defp eex_kind("#" <> _code), do: :comment
  defp eex_kind(_code), do: :silent

  defp newlines(code), do: code |> :binary.matches("\n") |> length()

  defp problems(:comment, _code), do: []

  defp problems(kind, code) do
    variable =
      case kind == :silent and Regex.run(~r/^\s*([a-z_]\w*)\s*=(?![=~>])/, code) do
        [_, name] -> [{:variable, name}]
        _ -> []
      end

    assigns = if Regex.match?(~r/(?<![@\w.:])assigns(?![\w:])/, code), do: [:assigns], else: []
    variable ++ assigns
  end

  defp issue_for(ctx, {:variable, name}, line_no) do
    format_issue(ctx,
      message:
        "`#{name}` is assigned in the template, so LiveView can't change-track it. " <>
          "Assign it before rendering and use `@#{name}`.",
      trigger: name,
      line_no: line_no
    )
  end

  defp issue_for(ctx, :assigns, line_no) do
    format_issue(ctx,
      message:
        "Using `assigns` in a template expression disables change tracking for it. " <>
          "Pass the specific `@assigns` it needs.",
      trigger: "assigns",
      line_no: line_no
    )
  end
end
