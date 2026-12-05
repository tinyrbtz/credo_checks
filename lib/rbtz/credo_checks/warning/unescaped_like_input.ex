defmodule Rbtz.CredoChecks.Warning.UnescapedLikeInput do
  use Credo.Check,
    id: "RBTZ0076",
    base_priority: :high,
    category: :warning,
    param_defaults: [escape_functions: [:escape_like]],
    explanations: [
      check: ~S"""
      Requires values interpolated or concatenated into an Ecto `like/2`
      or `ilike/2` pattern to be escaped.

      `%`, `_` and `\` are wildcards in a `LIKE` pattern, so a search
      built as `^"%#{search}%"` treats them in the user's input as
      wildcards too: searching for `%` matches every row, `_` matches any
      character, and a long run of them makes the database do far more
      work than the search deserves. Escape the input first.

      A value is escaped when it is wrapped in one of `escape_functions`
      (default `escape_like`), called with or without a module or through
      a pipe. Module attributes are trusted. A pattern passed in whole
      (`^pattern`) isn't checked.

      # Bad

          where(query, [t], ilike(t.name, ^"%#{search}%"))

      # Good

          where(query, [t], ilike(t.name, ^"%#{escape_like(search)}%"))

          def escape_like(value), do: String.replace(value, ["\\", "%", "_"], &("\\" <> &1))
      """,
      params: [
        escape_functions: "Names of functions that escape a value for a `LIKE` pattern."
      ]
    ]

  @doc false
  @impl Credo.Check
  def run(%SourceFile{} = source_file, params) do
    ctx = Context.build(source_file, params, __MODULE__)
    escapes = Params.get(params, :escape_functions, __MODULE__)
    result = Credo.Code.prewalk(source_file, &walk(&1, &2, escapes), ctx)
    result.issues
  end

  defp walk({op, meta, [_field, {:^, _, [pattern]}]} = ast, ctx, escapes)
       when op in [:like, :ilike] do
    if built?(pattern) and pattern |> dynamic_parts() |> Enum.any?(&(not escaped?(&1, escapes))),
      do: {ast, put_issue(ctx, issue_for(ctx, op, meta))},
      else: {ast, ctx}
  end

  defp walk(ast, ctx, _escapes), do: {ast, ctx}

  defp built?({op, _, _}) when op in [:<<>>, :<>], do: true
  defp built?(_pattern), do: false

  defp dynamic_parts(literal) when is_binary(literal), do: []
  defp dynamic_parts({:<<>>, _, parts}), do: Enum.flat_map(parts, &interpolated/1)
  defp dynamic_parts({:<>, _, [left, right]}), do: dynamic_parts(left) ++ dynamic_parts(right)
  defp dynamic_parts(expr), do: [expr]

  defp interpolated({:"::", _, [{{:., _, [Kernel, :to_string]}, _, [expr]}, _type]}), do: [expr]
  defp interpolated(_literal), do: []

  defp escaped?({:@, _, _attribute}, _escapes), do: true
  defp escaped?({:|>, _, [_value, call]}, escapes), do: escaped?(call, escapes)
  defp escaped?({{:., _, [_module, name]}, _, _args}, escapes), do: name in escapes
  defp escaped?({name, _, args}, escapes) when is_list(args), do: name in escapes
  defp escaped?(_expr, _escapes), do: false

  defp issue_for(ctx, op, meta) do
    format_issue(ctx,
      message:
        "Escape input built into a `#{op}` pattern with `escape_like/1` — otherwise `%` and `_` " <>
          "in it act as wildcards, and searching for `%` matches every row.",
      trigger: Atom.to_string(op),
      line_no: meta[:line]
    )
  end
end
