defmodule Rbtz.CredoChecks.Warning.LocalhostInProdCheckOrigin do
  use Credo.Check,
    id: "RBTZ0093",
    base_priority: :high,
    category: :warning,
    explanations: [
      check: """
      Forbids localhost origins (`http://localhost...`, `https://localhost...`,
      `//localhost...`, `http://127.0.0.1...`) in Phoenix `check_origin:`
      configuration inside a `:prod` config block or `config/prod.exs`.

      Allowing a localhost origin in production lets any process or page
      served on a user's local machine open authenticated WebSocket /
      LiveView connections to the production server (cross-site WebSocket
      hijacking). Keep localhost origins in `config/dev.exs` or a
      non-`:prod` branch.

      # Bad

          if config_env() == :prod do
            config :my_app, MyAppWeb.Endpoint,
              check_origin: ["https://example.com", "http://localhost:4000"]
          end

      # Good

          if config_env() == :prod do
            config :my_app, MyAppWeb.Endpoint,
              check_origin: ["https://example.com"]
          end
      """
    ]

  @localhost_regex ~r{^(?:https?:)?//(?:localhost|127\.0\.0\.1)(?::\d+)?(?:/|$)}i
  @localhost_prefix_regex ~r{^(?:https?:)?//(?:localhost|127\.0\.0\.1)(?:[:/]|$)}i

  @doc false
  @impl Credo.Check
  def run(%SourceFile{} = source_file, params) do
    ctx = Context.build(source_file, params, __MODULE__)
    in_prod? = Path.basename(source_file.filename) == "prod.exs"
    ast = Credo.SourceFile.ast(source_file)

    ast
    |> walk(ctx, in_prod?, 1)
    |> Map.fetch!(:issues)
    |> Enum.reverse()
  end

  defp walk({:if, meta, [condition, branches]}, ctx, in_prod?, line_no) when is_list(branches) do
    line = meta[:line] || line_no

    if prod_env_check?(condition) do
      ctx = walk(Keyword.get(branches, :do), ctx, true, line)
      walk(Keyword.get(branches, :else), ctx, false, line)
    else
      walk_children(branches, ctx, in_prod?, line)
    end
  end

  defp walk({:case, meta, [subject, [do: clauses]]}, ctx, in_prod?, line_no)
       when is_list(clauses) do
    line = meta[:line] || line_no

    if env_call?(subject) do
      Enum.reduce(clauses, ctx, fn {:->, clause_meta, [[pattern], body]}, acc ->
        walk(body, acc, pattern == :prod, clause_meta[:line] || line)
      end)
    else
      walk_children(clauses, ctx, in_prod?, line)
    end
  end

  defp walk({:check_origin, value}, ctx, true, line_no) do
    scan_origins(value, ctx, line_no)
  end

  defp walk({_form, meta, args}, ctx, in_prod?, line_no) when is_list(args) do
    walk_children(args, ctx, in_prod?, meta[:line] || line_no)
  end

  defp walk({left, right}, ctx, in_prod?, line_no) do
    ctx = walk(left, ctx, in_prod?, line_no)
    walk(right, ctx, in_prod?, line_no)
  end

  defp walk(list, ctx, in_prod?, line_no) when is_list(list) do
    walk_children(list, ctx, in_prod?, line_no)
  end

  defp walk(_other, ctx, _in_prod?, _line_no), do: ctx

  defp walk_children(list, ctx, in_prod?, line_no) do
    Enum.reduce(list, ctx, &walk(&1, &2, in_prod?, line_no))
  end

  defp prod_env_check?({:==, _, [lhs, :prod]}), do: env_call?(lhs)
  defp prod_env_check?({:==, _, [:prod, rhs]}), do: env_call?(rhs)
  defp prod_env_check?(_ast), do: false

  defp env_call?({:config_env, _, []}), do: true
  defp env_call?({{:., _, [{:__aliases__, _, [:Mix]}, :env]}, _, []}), do: true
  defp env_call?(_ast), do: false

  defp scan_origins(origin, ctx, line_no) when is_binary(origin) do
    if Regex.match?(@localhost_regex, origin) do
      put_issue(ctx, issue_for(ctx, origin, line_no))
    else
      ctx
    end
  end

  defp scan_origins({:<<>>, meta, [prefix | _]}, ctx, line_no) when is_binary(prefix) do
    if Regex.match?(@localhost_prefix_regex, prefix) do
      put_issue(ctx, issue_for(ctx, prefix, meta[:line] || line_no))
    else
      ctx
    end
  end

  defp scan_origins(list, ctx, line_no) when is_list(list) do
    Enum.reduce(list, ctx, &scan_origins(&1, &2, line_no))
  end

  defp scan_origins({:++, _, [left, right]}, ctx, line_no) do
    ctx = scan_origins(left, ctx, line_no)
    scan_origins(right, ctx, line_no)
  end

  defp scan_origins(_other, ctx, _line_no), do: ctx

  defp issue_for(ctx, origin, line_no) do
    format_issue(ctx,
      message:
        "Do not allow localhost origin `#{origin}` in production `check_origin` config — " <>
          "keep localhost origins in dev/test config.",
      trigger: origin,
      line_no: line_no
    )
  end
end
