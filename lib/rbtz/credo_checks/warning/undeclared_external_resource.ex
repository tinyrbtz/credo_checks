defmodule Rbtz.CredoChecks.Warning.UndeclaredExternalResource do
  use Credo.Check,
    id: "RBTZ0078",
    base_priority: :high,
    category: :warning,
    explanations: [
      check: """
      Requires modules that read files at compile time to tell Mix about
      them.

      Code in a module body (module attributes, comprehensions that define
      functions, `unquote` fragments) runs when the module compiles. Mix
      only recompiles a module when its source or a declared dependency
      changes, so a module that reads `priv/data.json` keeps the old
      contents after the file is edited, until something else forces a
      recompile. Dev, CI and a release built from a warm cache can then
      ship different data.

      - `File.read/1`, `File.read!/1` and `File.stream!/1` at compile time
        need an `@external_resource` in the module (or a
        `__mix_recompile__?/0`).
      - `Path.wildcard/1` and `File.ls/1` at compile time need
        `__mix_recompile__?/0`: `@external_resource` only tracks files that
        already exist, so a file added later is missed.

      Function bodies run at runtime and are not checked. Neither are
      `.exs` files, which are evaluated fresh every time.

      # Bad

          @countries "priv/countries.json" |> File.read!() |> JSON.decode!()

          @icons Path.wildcard("priv/icons/*.svg")

      # Good

          @external_resource "priv/countries.json"
          @countries "priv/countries.json" |> File.read!() |> JSON.decode!()

          @icons Path.wildcard("priv/icons/*.svg")
          def __mix_recompile__?, do: Path.wildcard("priv/icons/*.svg") != @icons
      """
    ]

  @defs [:def, :defp, :defmacro, :defmacrop]
  @reads [:read, :read!, :stream!]
  @listings [{:File, :ls}, {:File, :ls!}, {:Path, :wildcard}]

  @doc false
  @impl Credo.Check
  def run(%SourceFile{} = source_file, params) do
    if String.ends_with?(source_file.filename, ".ex") do
      ctx = Context.build(source_file, params, __MODULE__)
      result = Credo.Code.prewalk(source_file, &walk/2, ctx)
      result.issues
    else
      []
    end
  end

  defp walk({:defmodule, _, [_name, [do: body]]} = ast, ctx) do
    {_body, found} =
      Macro.prewalk(body, %{calls: [], declared?: false, recompile?: false}, &collect/2)

    ctx =
      for {kind, name, meta} <- found.calls,
          undeclared?(kind, found),
          reduce: ctx,
          do: (ctx -> put_issue(ctx, issue_for(ctx, kind, name, meta)))

    {ast, ctx}
  end

  defp walk(ast, ctx), do: {ast, ctx}

  defp collect({:defmodule, _, _}, found), do: {nil, found}

  defp collect({def, _, [head | _]} = ast, found) when def in @defs do
    {{:__block__, [], unquoted(ast)}, %{found | recompile?: found.recompile? or recompile?(head)}}
  end

  defp collect({:@, _, [{:external_resource, _, _}]} = ast, found),
    do: {ast, %{found | declared?: true}}

  defp collect({{:., _, [{:__aliases__, _, [:File]}, fun]}, meta, _} = ast, found)
       when fun in @reads,
       do: {ast, add_call(found, :read, "File.#{fun}", meta)}

  defp collect({{:., _, [{:__aliases__, _, [module]}, fun]}, meta, _} = ast, found)
       when {module, fun} in @listings,
       do: {ast, add_call(found, :listing, "#{module}.#{fun}", meta)}

  defp collect(ast, found), do: {ast, found}

  defp add_call(found, kind, name, meta), do: %{found | calls: [{kind, name, meta} | found.calls]}

  defp unquoted(ast) do
    {_ast, fragments} =
      Macro.prewalk(ast, [], fn
        {:unquote, _, [fragment]}, fragments -> {nil, [fragment | fragments]}
        node, fragments -> {node, fragments}
      end)

    fragments
  end

  defp recompile?({:__mix_recompile__?, _, _}), do: true
  defp recompile?(_head), do: false

  defp undeclared?(:read, found), do: not (found.declared? or found.recompile?)
  defp undeclared?(:listing, found), do: not found.recompile?

  defp issue_for(ctx, :read, name, meta) do
    format_issue(ctx,
      message:
        "Declare `@external_resource` for files read at compile time with `#{name}` — " <>
          "otherwise editing the file doesn't recompile this module.",
      trigger: name,
      line_no: meta[:line]
    )
  end

  defp issue_for(ctx, :listing, name, meta) do
    format_issue(ctx,
      message:
        "Define `__mix_recompile__?/0` for directories listed at compile time with `#{name}` — " <>
          "`@external_resource` can't see files added later.",
      trigger: name,
      line_no: meta[:line]
    )
  end
end
