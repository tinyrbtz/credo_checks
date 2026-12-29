defmodule Rbtz.CredoChecks.Warning.LiveViewFormCanBeRehydrated do
  use Credo.Check,
    id: "RBTZ0003",
    base_priority: :high,
    category: :warning,
    param_defaults: [phx_change_optional_in: []],
    explanations: [
      check: """
      Ensures that LiveView forms (i.e. forms with `phx-submit`) carry both an
      `id` attribute and a `phx-change` attribute.

      Without these two attributes, LiveView cannot rehydrate the form's state
      across reconnects or live patches: the user's input is silently lost when
      the form is re-rendered. The `id` lets LiveView identify the form across
      renders, and `phx-change` keeps the server-side form data in sync with
      the user's keystrokes so it can be replayed.

      Forms without `phx-submit` are not driven by LiveView and are exempt.

      Some components, such as a dialog, keep what was typed in the browser
      across a reconnect. List their tags in the `:phx_change_optional_in`
      param (default `[]`), e.g. `[".dialog", ".sheet"]`, and forms written
      inside them in the same template only need the `id`.

      # Bad

          <.form for={@form} phx-submit="save">
            <.input field={@form[:name]} />
          </.form>

          <form phx-submit="save">
            <input name="name" />
          </form>

      # Good

          <.form for={@form} id="profile-form" phx-submit="save" phx-change="validate">
            <.input field={@form[:name]} />
          </.form>

      The check scans `~H` sigils and `.heex` template files referenced by
      `embed_templates`.
      """,
      params: [
        phx_change_optional_in:
          "Tags of the components whose forms only need an `id`, as written in templates (default `[]`)."
      ]
    ]

  alias Rbtz.CredoChecks.HeexSource

  @form_tag ~S"<(?:form|Form\.form|\.form)\b"

  @doc false
  @impl Credo.Check
  def run(%SourceFile{} = source_file, params) do
    ctx = Context.build(source_file, params, __MODULE__)
    components = ctx.params.phx_change_optional_in
    tag_regex = tag_regex(components)

    source_file
    |> HeexSource.templates()
    |> Enum.reduce(ctx, &scan_template(&1, &2, tag_regex, components))
    |> Map.fetch!(:issues)
    |> Enum.reverse()
  end

  defp tag_regex(components) do
    [@form_tag | Enum.map(components, &"</?#{Regex.escape(&1)}(?![\\w.-])")]
    |> Enum.join("|")
    |> Regex.compile!()
  end

  defp scan_template(template, ctx, tag_regex, components) do
    template
    |> HeexSource.walk_tags(
      &detect_tag(&1, tag_regex),
      id: &HeexSource.has_id?/1,
      phx_change: &String.contains?(&1, "phx-change"),
      phx_submit: &String.contains?(&1, "phx-submit"),
      self_closing: &String.ends_with?(&1, "/")
    )
    |> Enum.reduce({ctx, 0}, &scan_tag(&1, &2, components))
    |> elem(0)
  end

  defp detect_tag(line, tag_regex) do
    case Regex.run(tag_regex, line, return: :index) do
      [{start, len}] -> {binary_part(line, start, len), binary_slice(line, (start + len)..-1//1)}
      nil -> nil
    end
  end

  defp scan_tag({_line, "</" <> _component, _presence}, {ctx, depth}, _components),
    do: {ctx, depth - 1}

  defp scan_tag({line_no, "<" <> name = trigger, presence}, {ctx, depth}, components) do
    cond do
      name not in components -> {check_form(ctx, trigger, line_no, presence, depth), depth}
      presence.self_closing -> {ctx, depth}
      true -> {ctx, depth + 1}
    end
  end

  defp check_form(ctx, trigger, line_no, %{phx_submit: true} = presence, depth) do
    has_change = presence.phx_change or depth > 0

    if presence.id and has_change do
      ctx
    else
      put_issue(ctx, issue_for(ctx, trigger, line_no, presence.id, has_change))
    end
  end

  defp check_form(ctx, _trigger, _line_no, _presence, _depth), do: ctx

  defp issue_for(ctx, trigger, line_no, has_id, has_chg) do
    missing =
      [{has_id, "id"}, {has_chg, "phx-change"}]
      |> Enum.reject(&elem(&1, 0))
      |> Enum.map_join(", ", &elem(&1, 1))

    format_issue(ctx,
      message:
        "Form with `phx-submit` is missing `#{missing}`. " <>
          "Without these attributes, LiveView cannot rehydrate the form across reconnects or live patches.",
      trigger: trigger,
      line_no: line_no
    )
  end
end
