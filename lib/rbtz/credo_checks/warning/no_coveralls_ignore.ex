defmodule Rbtz.CredoChecks.Warning.NoCoverallsIgnore do
  use Credo.Check,
    id: "RBTZ0071",
    base_priority: :high,
    category: :warning,
    explanations: [
      check: """
      Forbids `# coveralls-ignore-*` markers.

      Excluding lines from coverage keeps the percentage up while the code
      runs untested. The lines are either needed, so they deserve a test,
      or not needed, so they should be deleted. An ignore marker also
      outlives the reason it was added: code moved inside a
      `coveralls-ignore-start` block later is silently excluded too.

      # Bad

          # coveralls-ignore-start
          def handle_info(_msg, state), do: {:noreply, state}
          # coveralls-ignore-stop

      # Good

          test "ignores unknown messages", %{pid: pid} do
            send(pid, :unknown)
            assert Process.alive?(pid)
          end
      """
    ]

  @doc false
  @impl Credo.Check
  def run(%SourceFile{} = source_file, params) do
    ctx = Context.build(source_file, params, __MODULE__)

    {:ok, _ast, comments} =
      source_file |> SourceFile.source() |> Code.string_to_quoted_with_comments()

    for %{text: text, line: line_no} <- comments,
        [marker] <- [Regex.run(marker(), text, capture: :all_but_first)] do
      issue_for(ctx, marker, line_no)
    end
  end

  defp marker, do: ~r/^#\s*(coveralls-ignore-[\w\-]+)/

  defp issue_for(ctx, marker, line_no) do
    format_issue(ctx,
      message:
        "Remove `#{marker}` — test the code it covers, or delete the code if nothing needs it.",
      trigger: marker,
      line_no: line_no
    )
  end
end
