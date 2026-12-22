defmodule Rbtz.CredoChecks.Readability.PlaceholderTrailingEllipsis do
  use Credo.Check,
    id: "RBTZ0096",
    base_priority: :normal,
    category: :readability,
    explanations: [
      check: """
      Forbids trailing ellipses (`...` or `…`) in HEEx `placeholder`
      attributes.

      Input placeholders should be plain text without a trailing ellipsis
      (for example `placeholder="Search"` rather than `placeholder="Search..."`).

      The check inspects `placeholder="..."` and literal `placeholder={"..."}`
      attributes across `~H` sigils, `embed_templates`, and colocated
      `.html.heex` files. Dynamic expressions such as `placeholder={@hint}`
      are ignored.

      # Bad

          <.input field={@form[:query]} placeholder="Search..." />
          <.input field={@form[:email]} placeholder="you@example.com…" />

      # Good

          <.input field={@form[:query]} placeholder="Search" />
          <.input field={@form[:email]} placeholder="you@example.com" />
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
    |> Enum.sort_by(& &1.line_no)
  end

  defp scan_template({heex, line_fn}, ctx) do
    ctx =
      heex
      |> HeexSource.find_attr_bodies(~s(placeholder="), &HeexSource.capture_string/1)
      |> Enum.reduce(ctx, fn {offset, value}, acc ->
        maybe_put_issue(acc, value, line_fn.(offset))
      end)

    heex
    |> HeexSource.find_attr_bodies("placeholder={", &HeexSource.capture_interpolation/1)
    |> Enum.reduce(ctx, fn {offset, expr}, acc ->
      case Code.string_to_quoted(expr) do
        {:ok, value} when is_binary(value) -> maybe_put_issue(acc, value, line_fn.(offset))
        _ -> acc
      end
    end)
  end

  defp maybe_put_issue(ctx, value, line_no) do
    if value |> String.trim_trailing() |> String.ends_with?(["...", "…"]) do
      put_issue(ctx, issue_for(ctx, value, line_no))
    else
      ctx
    end
  end

  defp issue_for(ctx, value, line_no) do
    format_issue(ctx,
      message:
        "Remove the trailing ellipsis from `placeholder` — placeholders should be plain text.",
      trigger: value,
      line_no: line_no
    )
  end
end
