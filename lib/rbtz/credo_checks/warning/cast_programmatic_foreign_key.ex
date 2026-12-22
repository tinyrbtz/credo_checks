defmodule Rbtz.CredoChecks.Warning.CastProgrammaticForeignKey do
  use Credo.Check,
    id: "RBTZ0091",
    base_priority: :high,
    category: :warning,
    param_defaults: [allowed_fields: []],
    explanations: [
      check: """
      Forbids casting `*_id` foreign-key fields in `Ecto.Changeset.cast/3,4`.

      Casting foreign keys from external params lets callers overwrite
      ownership or parent references (mass assignment / IDOR). Set
      programmatic foreign keys on the struct (for example via
      `Ecto.build_assoc/3`) or with `Ecto.Changeset.put_change/3` instead.

      Fields in literal lists, `~w(...)a` sigils, `++` combinations, and
      module attributes defined in the same file are inspected. Use
      `allowed_fields:` for foreign keys that are genuinely user-selectable
      across the app, or disable a specific call with
      `# credo:disable-for-next-line`.

      # Bad

          def changeset(record, attrs) do
            record
            |> Ecto.Changeset.cast(attrs, [:title, :owner_id])
            |> Ecto.Changeset.validate_required([:title, :owner_id])
          end

      # Good

          def changeset(record, attrs) do
            record
            |> Ecto.Changeset.cast(attrs, [:title])
            |> Ecto.Changeset.validate_required([:title, :owner_id])
          end
      """,
      params: [
        allowed_fields: "List of `*_id` field atoms permitted in `cast/3,4`."
      ]
    ]

  @doc false
  @impl Credo.Check
  def run(%SourceFile{} = source_file, params) do
    ctx = Context.build(source_file, params, __MODULE__)
    allowed = params |> Params.get(:allowed_fields, __MODULE__) |> MapSet.new(&Atom.to_string/1)
    ast = Credo.SourceFile.ast(source_file)
    attrs = collect_module_attrs(ast)

    {_ast, ctx} = Macro.prewalk(ast, ctx, &walk(&1, &2, attrs, allowed))
    Enum.sort_by(ctx.issues, & &1.line_no)
  end

  defp collect_module_attrs(ast) do
    {_ast, attrs} =
      Macro.prewalk(ast, %{}, fn
        {:@, _, [{name, _, [value]}]} = node, acc when is_atom(name) ->
          {node, Map.put(acc, name, value)}

        node, acc ->
          {node, acc}
      end)

    attrs
  end

  defp walk({:|>, meta, [lhs, {callee, call_meta, args}]}, ctx, attrs, allowed)
       when is_list(args) do
    ctx = check_call({callee, call_meta, [lhs | args]}, ctx, attrs, allowed)
    {{:|>, meta, [lhs, {:__block__, [], args}]}, ctx}
  end

  defp walk(ast, ctx, attrs, allowed) do
    {ast, check_call(ast, ctx, attrs, allowed)}
  end

  defp check_call({callee, meta, [_struct, _params, fields | rest]}, ctx, attrs, allowed)
       when length(rest) <= 1 do
    if cast_callee?(callee) do
      offending =
        fields
        |> extract_field_names(attrs)
        |> Enum.filter(&(foreign_key?(&1) and not MapSet.member?(allowed, &1)))
        |> Enum.uniq()

      case offending do
        [] -> ctx
        keys -> put_issue(ctx, issue_for(ctx, keys, meta))
      end
    else
      ctx
    end
  end

  defp check_call(_ast, ctx, _attrs, _allowed), do: ctx

  defp cast_callee?(:cast), do: true
  defp cast_callee?({:., _, [{:__aliases__, _, [:Ecto, :Changeset]}, :cast]}), do: true
  defp cast_callee?(_callee), do: false

  defp extract_field_names(list, _attrs) when is_list(list) do
    for item <- list, is_atom(item), do: Atom.to_string(item)
  end

  defp extract_field_names({:sigil_w, _, [{:<<>>, _, [words]}, ~c"a"]}, _attrs)
       when is_binary(words) do
    String.split(words)
  end

  defp extract_field_names({:++, _, [left, right]}, attrs) do
    extract_field_names(left, attrs) ++ extract_field_names(right, attrs)
  end

  defp extract_field_names({:@, _, [{name, _, nil}]}, attrs) when is_atom(name) do
    case Map.fetch(attrs, name) do
      {:ok, value} -> extract_field_names(value, Map.delete(attrs, name))
      :error -> []
    end
  end

  defp extract_field_names(_ast, _attrs), do: []

  defp foreign_key?(name) do
    byte_size(name) > 3 and String.ends_with?(name, "_id")
  end

  defp issue_for(ctx, keys, meta) do
    formatted = Enum.map_join(keys, ", ", &"`:#{&1}`")

    format_issue(ctx,
      message:
        "Do not cast foreign key #{formatted} from external params — set programmatic " <>
          "foreign keys on the struct or with `put_change/3`.",
      trigger: ":#{hd(keys)}",
      line_no: meta[:line]
    )
  end
end
