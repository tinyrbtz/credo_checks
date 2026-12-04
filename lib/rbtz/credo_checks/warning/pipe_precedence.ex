defmodule Rbtz.CredoChecks.Warning.PipePrecedence do
  use Credo.Check,
    id: "RBTZ0068",
    base_priority: :high,
    category: :warning,
    explanations: [
      check: """
      Requires parentheses around an operator expression piped into a function.

      `|>` binds more loosely than `<>`, `++`, `--`, `in`, `not in` and
      arithmetic, so the whole operator expression is piped, not just its
      right-hand operand. Code written as if the pipe applied to the last
      operand compiles and silently does the wrong thing:

          "Hello " <> name |> String.capitalize()
          # => String.capitalize("Hello " <> name), so "Hello alice", not "Hello Alice"

      Write parentheses so the reader and the compiler agree on what is piped.
      Ranges (`1..n |> Enum.map(...)`) are left alone: piping the whole range
      is what that code means.

      # Bad

          "Hello " <> name |> String.capitalize()
          defaults ++ opts |> Keyword.new()
          total - discount |> max(0)

      # Good

          "Hello " <> String.capitalize(name)
          ("Hello " <> name) |> String.capitalize()
          (defaults ++ opts) |> Keyword.new()
          max(total - discount, 0)
      """
    ]

  @operators [:<>, :++, :--, :+++, :---, :in, :+, :-, :*, :/, :**]

  @doc false
  @impl Credo.Check
  def run(%SourceFile{} = source_file, params) do
    ctx = Context.build(source_file, params, __MODULE__)
    result = Credo.Code.prewalk(source_file, &walk/2, ctx)
    Enum.reverse(result.issues)
  end

  defp walk({:|>, _meta, [lhs, _rhs]} = ast, ctx) do
    case unparenthesized_operator(lhs) do
      nil -> {ast, ctx}
      {op, meta} -> {ast, put_issue(ctx, issue_for(ctx, op, meta))}
    end
  end

  defp walk(ast, ctx), do: {ast, ctx}

  defp unparenthesized_operator({:not, meta, [{:in, _, [_, _]}]}) do
    unless Keyword.has_key?(meta, :parens), do: {"not in", meta}
  end

  defp unparenthesized_operator({op, meta, [_ | _] = args})
       when op in @operators and length(args) >= 2 do
    unless Keyword.has_key?(meta, :parens), do: {to_string(op), meta}
  end

  defp unparenthesized_operator(_), do: nil

  defp issue_for(ctx, op, meta) do
    format_issue(ctx,
      message:
        "`|>` pipes the whole `#{op}` expression, not just its right operand. " <>
          "Wrap the part you mean to pipe in parentheses.",
      trigger: op,
      line_no: meta[:line]
    )
  end
end
