defmodule Rbtz.CredoChecks.Warning.CredoDisableWithoutCheck do
  use Credo.Check,
    id: "RBTZ0070",
    base_priority: :high,
    category: :warning,
    explanations: [
      check: """
      Requires every `# credo:disable-*` comment to name the check it
      disables.

      A bare disable turns off every check for that line, range or file.
      It hides the issue it was added for and every issue that arrives
      there later, including ones nobody would have chosen to ignore.
      Naming the check (or a `/regex/` of checks) keeps the rest working
      and tells the reader what was waived.

      # Bad

          # credo:disable-for-next-line
          def build(rows), do: IO.inspect(rows)

      # Good

          # credo:disable-for-next-line Credo.Check.Warning.IoInspect
          def build(rows), do: IO.inspect(rows)
      """
    ]

  @doc false
  @impl Credo.Check
  def run(%SourceFile{} = source_file, params) do
    ctx = Context.build(source_file, params, __MODULE__)

    {:ok, _ast, comments} =
      source_file |> SourceFile.source() |> Code.string_to_quoted_with_comments()

    for %{text: text, line: line_no} <- comments,
        [instruction] <- [Regex.run(bare_disable(), text, capture: :all_but_first)] do
      issue_for(ctx, instruction, line_no)
    end
  end

  defp bare_disable, do: ~r/^#\s*(credo:disable-for-[\w\-\:]+)\s*$/

  defp issue_for(ctx, instruction, line_no) do
    format_issue(ctx,
      message:
        "Name the check this comment disables — a bare `#{instruction}` " <>
          "silences every check here, including future issues.",
      trigger: instruction,
      line_no: line_no
    )
  end
end
