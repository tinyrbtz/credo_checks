defmodule Rbtz.CredoChecks.Warning.ExpensiveCallInTemplate do
  use Credo.Check,
    id: "RBTZ0084",
    base_priority: :high,
    category: :warning,
    param_defaults: [modules: ["Repo", "Req"]],
    explanations: [
      check: ~S"""
      Forbids database and HTTP calls inside HEEx templates.

      A template re-renders whenever an assign it uses changes, so a
      query in it runs on every keystroke of a form, every PubSub update
      and every reconnect, and its result isn't tracked as an assign.
      Load the data in `mount/3`, `handle_params/3` or `handle_event/3`
      (or with `assign_async/3`) and render the assign.

      Calls are matched by the last segment of the module name
      (`MyApp.Repo.all` matches `"Repo"`). Set `modules:` to add context
      modules whose functions query the database, keeping the defaults
      you want: `modules: ["Repo", "Req", "Accounts"]`.

      # Bad

          <p>{length(Repo.preload(@team, :users).users)} members</p>

      # Good

          <p>{@member_count} members</p>
      """,
      params: [
        modules: "Last segments of module names whose calls are forbidden in templates."
      ]
    ]

  alias Rbtz.CredoChecks.HeexSource

  @doc false
  @impl Credo.Check
  def run(%SourceFile{} = source_file, params) do
    ctx = Context.build(source_file, params, __MODULE__)
    regex = params |> Params.get(:modules, __MODULE__) |> call_regex()

    source_file
    |> HeexSource.templates()
    |> Enum.reduce(ctx, &scan_template(&1, &2, regex))
    |> Map.fetch!(:issues)
    |> Enum.reverse()
  end

  defp call_regex(modules) do
    names = Enum.map_join(modules, "|", &Regex.escape/1)
    Regex.compile!("(?<![\\w.])(?:[A-Z]\\w*\\.)*(?:#{names})\\.[a-z_]\\w*[!?]?")
  end

  defp scan_template({heex, line_fn}, ctx, regex) do
    heex
    |> String.split("\n")
    |> Enum.with_index()
    |> Enum.reduce(ctx, fn {line, idx}, ctx ->
      regex
      |> Regex.scan(line)
      |> Enum.reduce(ctx, fn [call], ctx ->
        put_issue(ctx, issue_for(ctx, call, line_fn.(idx)))
      end)
    end)
  end

  defp issue_for(ctx, call, line_no) do
    format_issue(ctx,
      message:
        "`#{call}` in a template runs on every render. Load it in `mount`, `handle_params` " <>
          "or `handle_event` (or with `assign_async`) and render the assign.",
      trigger: call,
      line_no: line_no
    )
  end
end
