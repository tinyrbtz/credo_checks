defmodule Rbtz.CredoChecks.Warning.TargetBlankWithoutNoopener do
  use Credo.Check,
    id: "RBTZ0097",
    base_priority: :high,
    category: :warning,
    explanations: [
      check: """
      Requires HEEx tags with `target="_blank"` to include `noopener` in
      their `rel` attribute.

      Opening a link in a new tab without `rel="noopener"` (typically
      `rel="noopener noreferrer"`) can grant the opened page `window.opener`
      access in older browsers and allows the new page to run in the same
      browsing context group. Explicitly declaring `rel="noopener noreferrer"`
      documents and enforces the isolation across all browsers.

      # Bad

          <.link href="https://example.com" target="_blank">Docs</.link>
          <a href={@url} target="_blank" rel="noreferrer">External</a>

      # Good

          <.link href="https://example.com" target="_blank" rel="noopener noreferrer">
            Docs
          </.link>
      """
    ]

  alias Rbtz.CredoChecks.HeexSource

  @tag_open_regex ~r/<\.?[A-Za-z][A-Za-z0-9._-]*(?=[\s>])(?:[^>{]|\{[^}]*\})*>/s
  @target_blank_regex ~r/\starget=(?:"_blank"|'_blank'|\{"_blank"\})/
  @rel_noopener_regex ~r/\srel=(?:"[^"]*\bnoopener\b[^"]*"|'[^']*\bnoopener\b[^']*'|\{[^}]*\bnoopener\b[^}]*\})/s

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
    @tag_open_regex
    |> Regex.scan(heex, return: :index)
    |> Enum.reduce(ctx, fn [{start, length}], acc ->
      tag = binary_part(heex, start, length)

      if Regex.match?(@target_blank_regex, tag) and not Regex.match?(@rel_noopener_regex, tag) do
        line_no = heex |> binary_part(0, start) |> HeexSource.count_newlines() |> line_fn.()
        put_issue(acc, issue_for(acc, line_no))
      else
        acc
      end
    end)
  end

  defp issue_for(ctx, line_no) do
    format_issue(ctx,
      message:
        ~s|Add `rel="noopener noreferrer"` (including `noopener`) to tags with `target="_blank"`.|,
      trigger: ~s(target="_blank"),
      line_no: line_no
    )
  end
end
