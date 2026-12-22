defmodule Rbtz.CredoChecks.Warning.DstUnsafeDateTimeNewBang do
  use Credo.Check,
    id: "RBTZ0100",
    base_priority: :high,
    category: :warning,
    explanations: [
      check: """
      Forbids calling `DateTime.new!/3,4` with a time zone other than
      `"Etc/UTC"` in application code.

      In any time zone that observes Daylight Saving Time, a local date and
      time can fall in a spring-forward gap (`{:gap, just_before, just_after}`)
      or a fall-back overlap (`{:ambiguous, first, second}`). `DateTime.new!/3`
      raises `ArgumentError` on both, crashing only on DST transition days.

      Use `DateTime.new/3` and handle `{:ok, dt}`, `{:ambiguous, first, second}`,
      and `{:gap, before_dt, after_dt}` explicitly. `DateTime.new!/2` and
      `DateTime.new!(date, time, "Etc/UTC")` are always safe. Test files are
      skipped so test fixtures can build known timestamps concisely.

      # Bad

          DateTime.new!(date, time, "America/New_York")
          DateTime.new!(date, ~T[00:00:00], user_time_zone)

      # Good

          DateTime.new!(date, time, "Etc/UTC")
          DateTime.new!(date, time)

          case DateTime.new(date, time, user_time_zone) do
            {:ok, dt} -> dt
            {:ambiguous, first, _second} -> first
            {:gap, _before_dt, after_dt} -> after_dt
          end
      """
    ]

  alias Rbtz.CredoChecks.TestSource

  @doc false
  @impl Credo.Check
  def run(%SourceFile{} = source_file, params) do
    if TestSource.test_file?(source_file.filename) do
      []
    else
      ctx = Context.build(source_file, params, __MODULE__)
      result = Credo.Code.prewalk(source_file, &walk/2, ctx)
      Enum.sort_by(result.issues, & &1.line_no)
    end
  end

  defp walk({:|>, meta, [lhs, {callee, call_meta, args}]}, ctx) when is_list(args) do
    ctx = check_call({callee, call_meta, [lhs | args]}, ctx)
    {{:|>, meta, [lhs, {:__block__, [], args}]}, ctx}
  end

  defp walk(ast, ctx), do: {ast, check_call(ast, ctx)}

  defp check_call(
         {{:., _, [{:__aliases__, _, [:DateTime]}, :new!]}, meta,
          [_date, _time, time_zone | rest]},
         ctx
       )
       when length(rest) <= 1 and time_zone != "Etc/UTC" do
    put_issue(ctx, issue_for(ctx, meta))
  end

  defp check_call(_ast, ctx), do: ctx

  defp issue_for(ctx, meta) do
    format_issue(ctx,
      message:
        "`DateTime.new!/3` raises on DST gaps and ambiguous times outside `\"Etc/UTC\"`. " <>
          "Use `DateTime.new/3` and handle `:gap` and `:ambiguous` explicitly.",
      trigger: "DateTime.new!",
      line_no: meta[:line]
    )
  end
end
