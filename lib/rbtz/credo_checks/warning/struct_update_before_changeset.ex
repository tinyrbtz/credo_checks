defmodule Rbtz.CredoChecks.Warning.StructUpdateBeforeChangeset do
  use Credo.Check,
    id: "RBTZ0077",
    base_priority: :high,
    category: :warning,
    explanations: [
      check: """
      Forbids updating a struct (`%{struct | ...}`, `Map.put/3`,
      `Map.merge/2`, `struct/2`) and then building a changeset from it.

      A changeset tracks changes against its data, and `Repo.update/2`
      writes only the changes. A field set on the struct beforehand is
      part of the data, not a change, so the update silently leaves it
      out: the returned record shows the new value while the database
      keeps the old one. Put the value on the changeset instead, with
      `put_change/3` or `change/2`.

      The check fires when the updated struct is the first argument to a
      function whose name ends in `changeset`, or to `change/2` or
      `cast/4` (local or `Ecto.Changeset`).

      # Bad

          %{user | confirmed: true}
          |> User.changeset(attrs)
          |> Repo.update()

      # Good

          user
          |> User.changeset(attrs)
          |> put_change(:confirmed, true)
          |> Repo.update()
      """
    ]

  @changeset_functions [:change, :cast]

  @doc false
  @impl Credo.Check
  def run(%SourceFile{} = source_file, params) do
    ctx = Context.build(source_file, params, __MODULE__)
    result = Credo.Code.prewalk(source_file, &walk/2, ctx)
    result.issues
  end

  defp walk({:|>, meta, [subject, call]} = ast, ctx), do: check(ast, ctx, call, subject, meta)
  defp walk({_, meta, [subject | _]} = ast, ctx), do: check(ast, ctx, ast, subject, meta)
  defp walk(ast, ctx), do: {ast, ctx}

  defp check(ast, ctx, call, subject, meta) do
    if changeset_call?(call) and updated?(subject),
      do: {ast, put_issue(ctx, issue_for(ctx, meta))},
      else: {ast, ctx}
  end

  defp changeset_call?({{:., _, [{:__aliases__, _, [:Ecto, :Changeset]}, name]}, _, args})
       when name in @changeset_functions and is_list(args),
       do: true

  defp changeset_call?({{:., _, [_module, name]}, _, args}) when is_list(args),
    do: changeset_name?(name)

  defp changeset_call?({name, _, args}) when name in @changeset_functions and is_list(args),
    do: true

  defp changeset_call?({name, _, args}) when is_atom(name) and is_list(args),
    do: changeset_name?(name)

  defp changeset_call?(_ast), do: false

  defp changeset_name?(name), do: name |> Atom.to_string() |> String.ends_with?("changeset")

  defp updated?({:%{}, _, [{:|, _, _}]}), do: true
  defp updated?({:|>, _, [_subject, call]}), do: updated?(call)

  defp updated?({{:., _, [{:__aliases__, _, [:Map]}, name]}, _, _}) when name in [:put, :merge],
    do: true

  defp updated?({name, _, args}) when name in [:struct, :struct!] and is_list(args), do: true
  defp updated?(_ast), do: false

  defp issue_for(ctx, meta) do
    format_issue(ctx,
      message:
        "Set this on the changeset with `put_change/3` or `change/2` — a value put on the " <>
          "struct is data, not a change, so `Repo.update` silently skips it.",
      trigger: "changeset",
      line_no: meta[:line]
    )
  end
end
