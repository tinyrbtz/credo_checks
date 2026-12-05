defmodule Rbtz.CredoChecks.Warning.DestructureKeywordValidateAsMap do
  use Credo.Check,
    id: "RBTZ0031",
    base_priority: :normal,
    category: :warning,
    explanations: [
      check: """
      Requires destructuring the result of `Keyword.validate!/2` as a map
      rather than matching it against a keyword-list pattern.

      `Keyword.validate!/2` returns the keys in the order they appear in the
      *input* keyword list, with missing defaults first. That means
      `[a: a, b: b] = Keyword.validate!(opts, a: 1, b: 2)` only matches when
      the caller happens to pass `[a: ..., b: ...]` — flip the call site to
      `[b: ..., a: ...]` and the pattern crashes at runtime. Piping through
      `Enum.sort/1` first makes a list pattern work, but ties the pattern to
      alphabetical order. A map pattern doesn't depend on order at all, and
      still raises `MatchError` when a key without a default is missing.

      Binding the result to a variable, or calling it purely for its
      raise-on-unknown-key side effect, is fine and not flagged.

      # Bad

          [foo: foo, bar: bar] = Keyword.validate!(opts, foo: 1, bar: 2)

          [bar: bar, foo: foo] = opts |> Keyword.validate!(foo: 1, bar: 2) |> Enum.sort()

      # Good

          %{bar: bar, foo: foo} = opts |> Keyword.validate!(foo: 1, bar: 2) |> Map.new()
      """
    ]

  @doc false
  @impl Credo.Check
  def run(%SourceFile{} = source_file, params) do
    ctx = Context.build(source_file, params, __MODULE__)
    result = Credo.Code.prewalk(source_file, &walk/2, ctx)
    Enum.reverse(result.issues)
  end

  defp walk({op, _meta, [pattern, rhs]} = ast, ctx)
       when op in [:=, :<-] and is_list(pattern) and pattern != [] do
    case validate_call(rhs) do
      {:ok, call} -> {ast, put_issue(ctx, issue_for(ctx, call))}
      :error -> {ast, ctx}
    end
  end

  defp walk(ast, ctx), do: {ast, ctx}

  defp validate_call({:|>, _, [inner, {{:., _, [{:__aliases__, _, [:Enum]}, :sort]}, _, []}]}),
    do: validate_call(inner)

  defp validate_call({:|>, _, [_, call]}), do: validate_call(call)

  defp validate_call({{:., _, [{:__aliases__, _, [:Keyword]}, :validate!]}, _, _} = call),
    do: {:ok, call}

  defp validate_call(_), do: :error

  defp issue_for(ctx, {_, meta, _}) do
    format_issue(ctx,
      message:
        "Destructure the result of `Keyword.validate!/2` as a map " <>
          "(`%{a: a} = opts |> Keyword.validate!(a: 1) |> Map.new()`) instead of matching a keyword list, " <>
          "which depends on the caller's key order.",
      trigger: "Keyword.validate!",
      line_no: meta[:line]
    )
  end
end
