defmodule Rbtz.CredoChecks.Warning.ExternalUrlInLinkNavigate do
  use Credo.Check,
    id: "RBTZ0101",
    base_priority: :high,
    category: :warning,
    explanations: [
      check: """
      Forbids passing an external `http://` or `https://` URL to `navigate`
      (or `patch`) on `<.link>` in HEEx templates.

      `navigate` and `patch` perform internal Phoenix LiveView navigation.
      External URLs must use `href` so the browser performs a normal
      navigation instead of handing the URL to LiveView's client router.

      # Bad

          <.link navigate="https://example.com/docs">Docs</.link>
          <.link navigate={"https://example.com/\#{@slug}"}>Docs</.link>
          <.link patch="http://example.com">External</.link>

      # Good

          <.link href="https://example.com/docs">Docs</.link>
          <.link navigate={~p"/docs"}>Docs</.link>
      """
    ]

  alias Rbtz.CredoChecks.HeexSource

  @link_tag_regex ~r/<(?:\.link|Phoenix\.Component\.link)(?=[\s>])(?:[^>{]|\{[^}]*\})*>/s
  @external_nav_regex ~r/\s(navigate|patch)=(?:"https?:\/\/[^"]*"|'https?:\/\/[^']*'|\{"https?:\/\/[^"]*"\})/i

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
    @link_tag_regex
    |> Regex.scan(heex, return: :index)
    |> Enum.reduce(ctx, fn [{start, length}], acc ->
      tag = binary_part(heex, start, length)

      case Regex.run(@external_nav_regex, tag) do
        [_match, attr] ->
          line_no = heex |> binary_part(0, start) |> HeexSource.count_newlines() |> line_fn.()
          put_issue(acc, issue_for(acc, attr, line_no))

        nil ->
          acc
      end
    end)
  end

  defp issue_for(ctx, attr, line_no) do
    format_issue(ctx,
      message:
        "Use `href` instead of `#{attr}` on `<.link>` for external `http(s)://` URLs — " <>
          "`#{attr}` is for internal LiveView navigation.",
      trigger: attr,
      line_no: line_no
    )
  end
end
