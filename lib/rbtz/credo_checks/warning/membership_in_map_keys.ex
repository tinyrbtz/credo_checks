defmodule Rbtz.CredoChecks.Warning.MembershipInMapKeys do
  use Credo.Check,
    id: "RBTZ0074",
    base_priority: :normal,
    category: :warning,
    explanations: [
      check: """
      Forbids testing key membership through `Map.keys/1`.

      `key in Map.keys(map)` builds a list of every key and then scans it,
      so each check is linear in the map's size where `Map.has_key?/2` is
      a constant-time lookup. Inside a loop over the same map it turns an
      O(n) pass into O(n²).

      # Bad

          key in Map.keys(map)

          map |> Map.keys() |> Enum.member?(key)

      # Good

          Map.has_key?(map, key)
      """
    ]

  @doc false
  @impl Credo.Check
  def run(%SourceFile{} = source_file, params) do
    ctx = Context.build(source_file, params, __MODULE__)
    result = Credo.Code.prewalk(source_file, &walk/2, ctx)
    result.issues
  end

  defp walk({:in, meta, [_key, keys]} = ast, ctx), do: check(ast, ctx, keys, meta)

  defp walk({{:., _, [{:__aliases__, _, [:Enum]}, :member?]}, meta, [keys, _key]} = ast, ctx),
    do: check(ast, ctx, keys, meta)

  defp walk(
         {:|>, meta, [keys, {{:., _, [{:__aliases__, _, [:Enum]}, :member?]}, _, [_]}]} = ast,
         ctx
       ),
       do: check(ast, ctx, keys, meta)

  defp walk(ast, ctx), do: {ast, ctx}

  defp check(ast, ctx, keys, meta) do
    if map_keys?(keys),
      do: {ast, put_issue(ctx, issue_for(ctx, meta))},
      else: {ast, ctx}
  end

  defp map_keys?({{:., _, [{:__aliases__, _, [:Map]}, :keys]}, _, [_map]}), do: true
  defp map_keys?({:|>, _, [_map, {{:., _, [{:__aliases__, _, [:Map]}, :keys]}, _, []}]}), do: true
  defp map_keys?(_ast), do: false

  defp issue_for(ctx, meta) do
    format_issue(ctx,
      message:
        "Use `Map.has_key?/2` instead of searching `Map.keys/1` — it's a lookup, not a list scan.",
      trigger: "Map.keys",
      line_no: meta[:line]
    )
  end
end
