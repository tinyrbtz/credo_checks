defmodule Rbtz.CredoChecks.Readability.ClassAttrFormatting do
  use Credo.Check,
    id: "RBTZ0029",
    base_priority: :normal,
    category: :readability,
    explanations: [
      check: ~s"""
      Requires interpolated HEEx `class` attributes with multiple values to use
      list syntax.

      Comma-separated content inside `class={}` without surrounding brackets
      either fails to compile or is silently parsed as a tuple/keyword list.
      Wrap the values in `[...]`. The most common shape this catches in
      practice is an unparenthesized `if` whose keyword-list commas leak to the
      top level of the attribute expression.

      The check inspects every `~H` sigil and every `.heex` template
      referenced via `embed_templates`.

      # Bad

          <a class={if @cond, do: "x", else: "y"}>...</a>

      # Good

          <a class={if(@cond, do: "x", else: "y")}>...</a>
          <a class={["px-2", @cond && "font-bold"]}>...</a>
      """
    ]

  alias Rbtz.CredoChecks.HeexSource

  @doc false
  @impl Credo.Check
  def run(%SourceFile{} = source_file, params) do
    ctx = Context.build(source_file, params, __MODULE__)

    source_file
    |> HeexSource.templates()
    |> Enum.reduce(ctx, &scan_template/2)
    |> Map.fetch!(:issues)
    |> Enum.reverse()
  end

  defp scan_template({heex, line_fn}, ctx) do
    heex
    |> HeexSource.find_attr_bodies("class={", &HeexSource.capture_interpolation/1)
    |> Enum.filter(fn {_offset, content} -> needs_brackets?(content) end)
    |> Enum.reduce(ctx, fn {offset, _content}, ctx ->
      put_issue(ctx, issue_for(ctx, line_fn.(offset)))
    end)
  end

  defp needs_brackets?(content) do
    trimmed = String.trim_leading(content)

    not String.starts_with?(trimmed, "[") and HeexSource.top_level_comma?(content)
  end

  defp issue_for(ctx, line_no) do
    format_issue(ctx,
      message:
        ~s(Wrap multiple `class={...}` values in a list: `class={["a", "b"]}` instead of ) <>
          ~s(comma-separated values without brackets. Bare commas at the top level are invalid HEEx.),
      trigger: "class={",
      line_no: line_no
    )
  end
end
