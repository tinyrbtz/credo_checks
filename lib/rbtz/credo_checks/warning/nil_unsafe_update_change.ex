defmodule Rbtz.CredoChecks.Warning.NilUnsafeUpdateChange do
  use Credo.Check,
    id: "RBTZ0090",
    base_priority: :high,
    category: :warning,
    explanations: [
      check: """
      Forbids passing `&String.trim/1`, `&String.upcase/1`,
      `&String.downcase/1`, `&String.trim_leading/1`, or
      `&String.trim_trailing/1` directly to `Ecto.Changeset.update_change/3`.

      When a field is explicitly cleared to `nil` (for example `%{email: nil}`
      or a blank form input cast to `nil`), `update_change/3` still invokes
      the callback with `nil`. Those `String` functions require a binary and
      raise `FunctionClauseError` on `nil`.

      Guard the callback against `nil` (for example with
      `&(&1 && String.trim(&1))` or a multi-clause function).

      # Bad

          changeset
          |> Ecto.Changeset.update_change(:email, &String.trim/1)
          |> Ecto.Changeset.update_change(:email, &String.downcase/1)

      # Good

          changeset
          |> Ecto.Changeset.update_change(:email, fn
            value when is_binary(value) -> value |> String.trim() |> String.downcase()
            value -> value
          end)
      """
    ]

  @nil_unsafe_functions [:trim, :trim_leading, :trim_trailing, :upcase, :downcase]

  @doc false
  @impl Credo.Check
  def run(%SourceFile{} = source_file, params) do
    ctx = Context.build(source_file, params, __MODULE__)
    result = Credo.Code.prewalk(source_file, &walk/2, ctx)
    result.issues
  end

  defp walk({:|>, _, [_lhs, {callee, meta, [_field, fun]}]} = ast, ctx) do
    {ast, check_call(callee, fun, meta, ctx)}
  end

  defp walk({callee, meta, [_changeset, _field, fun]} = ast, ctx) do
    {ast, check_call(callee, fun, meta, ctx)}
  end

  defp walk(ast, ctx), do: {ast, ctx}

  defp check_call(callee, fun, meta, ctx) do
    with true <- update_change_callee?(callee),
         {:ok, fun_name} <- nil_unsafe_string_fn(fun) do
      put_issue(ctx, issue_for(ctx, fun_name, meta))
    else
      _ -> ctx
    end
  end

  defp update_change_callee?(:update_change), do: true

  defp update_change_callee?({:., _, [{:__aliases__, _, [:Ecto, :Changeset]}, :update_change]}),
    do: true

  defp update_change_callee?(_callee), do: false

  defp nil_unsafe_string_fn(
         {:&, _, [{:/, _, [{{:., _, [{:__aliases__, _, [:String]}, fun]}, _, []}, 1]}]}
       )
       when fun in @nil_unsafe_functions,
       do: {:ok, fun}

  defp nil_unsafe_string_fn(
         {:&, _, [{{:., _, [{:__aliases__, _, [:String]}, fun]}, _, [{:&, _, [1]}]}]}
       )
       when fun in @nil_unsafe_functions,
       do: {:ok, fun}

  defp nil_unsafe_string_fn(_fun), do: :error

  defp issue_for(ctx, fun_name, meta) do
    format_issue(ctx,
      message:
        "`String.#{fun_name}/1` raises `FunctionClauseError` when the change value is `nil`. " <>
          "Guard against `nil` before transforming the value.",
      trigger: "String.#{fun_name}",
      line_no: meta[:line]
    )
  end
end
