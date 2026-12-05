defmodule Rbtz.CredoChecks.Warning.RepoInLoop do
  use Credo.Check,
    id: "RBTZ0082",
    base_priority: :normal,
    category: :warning,
    explanations: [
      check: """
      Forbids `Repo` calls inside a loop: `for` comprehensions and the
      callbacks passed to `Enum`, `Stream` and `Task.async_stream`.

      A query per item (N+1) costs a database round trip each time. With
      a handful of test rows it's invisible; with real data a page or a
      job makes hundreds or thousands of queries and holds a pool
      connection the whole time. Load or write the batch at once instead:

      - reads → one query with `where: x.id in ^ids`, or `Repo.preload/2`
        on the whole list
      - writes → `Repo.insert_all/3`, `Repo.update_all/3`, or an
        `Ecto.Multi` built in the loop and run once

      `Repo.insert_all`, `Repo.update_all` and `Repo.delete_all` are
      allowed, since a loop over chunks with them is how batching is
      done. The query that produces the loop's list (the first `for`
      generator, the first argument of an `Enum` call) runs once and is
      allowed too, and so are loops over a literal list or a module
      attribute: their length is fixed in the code, so they make a known
      number of queries, not one per row. Only `.ex` files are checked:
      tests, seeds and migrations are scripts where a loop of inserts is
      expected.

      # Bad

          Enum.map(users, fn user -> Repo.preload(user, :team) end)

      # Good

          Repo.preload(users, :team)
      """
    ]

  @bulk [:insert_all, :update_all, :delete_all]

  @doc false
  @impl Credo.Check
  def run(%SourceFile{} = source_file, params) do
    if String.ends_with?(source_file.filename, ".ex") do
      ctx = Context.build(source_file, params, __MODULE__)
      result = source_file |> SourceFile.ast() |> scan(false, ctx)
      result.issues
    else
      []
    end
  end

  defp scan({:for, _, [first | rest] = clauses}, in_loop?, ctx) do
    generators = for {:<-, _, [_pattern, enum]} <- clauses, do: enum
    scan(rest, in_loop? or not Enum.all?(generators, &bounded?/1), scan(first, in_loop?, ctx))
  end

  defp scan(
         {:|>, _, [subject, {{:., _, [{:__aliases__, _, [mod]}, _]} = call, meta, args}]},
         in_loop?,
         ctx
       )
       when mod in [:Enum, :Stream, :Task] and is_list(args),
       do: scan({call, meta, [subject | args]}, in_loop?, ctx)

  defp scan({{:., _, [{:__aliases__, _, [mod]}, fun]}, _, [enum | rest]}, in_loop?, ctx)
       when mod in [:Enum, :Stream] or (mod == :Task and fun == :async_stream) do
    callback_in_loop? = in_loop? or not bounded?(enum)
    Enum.reduce(rest, scan(enum, in_loop?, ctx), &scan_arg(&1, in_loop?, callback_in_loop?, &2))
  end

  defp scan({{:., _, [{:__aliases__, _, parts}, fun]}, meta, args}, in_loop?, ctx)
       when is_list(args) do
    ctx =
      if in_loop? and List.last(parts) == :Repo and fun not in @bulk,
        do: put_issue(ctx, issue_for(ctx, fun, meta)),
        else: ctx

    scan(args, in_loop?, ctx)
  end

  defp scan({form, _, args}, in_loop?, ctx), do: scan(args, in_loop?, scan(form, in_loop?, ctx))
  defp scan({left, right}, in_loop?, ctx), do: scan(right, in_loop?, scan(left, in_loop?, ctx))

  defp scan(list, in_loop?, ctx) when is_list(list),
    do: Enum.reduce(list, ctx, &scan(&1, in_loop?, &2))

  defp scan(_leaf, _in_loop?, ctx), do: ctx

  defp scan_arg({callback, _, _} = arg, _in_loop?, callback_in_loop?, ctx)
       when callback in [:fn, :&],
       do: scan(arg, callback_in_loop?, ctx)

  defp scan_arg(arg, in_loop?, _callback_in_loop?, ctx), do: scan(arg, in_loop?, ctx)

  defp bounded?(list) when is_list(list), do: true
  defp bounded?({:@, _, [{name, _, context}]}) when is_atom(name) and is_atom(context), do: true
  defp bounded?(_enum), do: false

  defp issue_for(ctx, fun, meta) do
    format_issue(ctx,
      message:
        "`Repo.#{fun}` inside a loop runs one query per item (N+1). Query or write the whole " <>
          "batch at once (`where: x.id in ^ids`, `Repo.preload/2` on the list, `Repo.insert_all/3`).",
      trigger: "Repo.#{fun}",
      line_no: meta[:line]
    )
  end
end
