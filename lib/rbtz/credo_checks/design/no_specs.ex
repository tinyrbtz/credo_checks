defmodule Rbtz.CredoChecks.Design.NoSpecs do
  use Credo.Check,
    id: "RBTZ0067",
    base_priority: :normal,
    category: :design,
    explanations: [
      check: """
      Forbids `@spec`.

      Without Dialyzer nothing checks a `@spec` against the function it
      describes, so specs drift as code changes and then mislead readers into
      trusting a contract the code no longer honours. Function names,
      pattern-matched arguments, guards and `@doc` carry the same information
      and can't go stale silently.

      `@type`, `@typep`, `@opaque` and `@callback` are left alone: types name
      shapes the code passes around, and callbacks define behaviours the
      compiler checks implementations against.

      # Bad

          @spec parse(String.t()) :: {:ok, map()} | {:error, term()}
          def parse(json), do: JSON.decode(json)

      # Good

          def parse(json), do: JSON.decode(json)
      """
    ]

  @doc false
  @impl Credo.Check
  def run(%SourceFile{} = source_file, params) do
    ctx = Context.build(source_file, params, __MODULE__)
    result = Credo.Code.prewalk(source_file, &walk/2, ctx)
    Enum.reverse(result.issues)
  end

  defp walk({:@, meta, [{:spec, _, args}]} = ast, ctx) when is_list(args) do
    {ast, put_issue(ctx, issue_for(ctx, meta))}
  end

  defp walk(ast, ctx), do: {ast, ctx}

  defp issue_for(ctx, meta) do
    format_issue(ctx,
      message:
        "Remove this `@spec`: nothing checks it without Dialyzer, so it can drift from the code.",
      trigger: "@spec",
      line_no: meta[:line]
    )
  end
end
