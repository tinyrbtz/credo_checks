defmodule Rbtz.CredoChecks.Warning.UnhandledAsyncResult do
  use Credo.Check,
    id: "RBTZ0089",
    base_priority: :high,
    category: :warning,
    explanations: [
      check: """
      Requires every `start_async/3,4` with a literal atom name to have a
      `handle_async/3` clause for that name in the same module.

      The task's result is delivered to `handle_async/3`. Without a
      matching clause the LiveView crashes when the task finishes: after
      the page has rendered and the work is done, usually on a slow path
      tests don't wait for.

      Modules with a `handle_async/3` clause whose name is a variable (a
      catch-all) are skipped, as are non-atom names. `assign_async/3`
      doesn't need `handle_async/3` and isn't checked.

      # Bad

          start_async(socket, :forecast, fn -> fetch_forecast() end)

          def handle_async(:weather, {:ok, forecast}, socket), do: ...

      # Good

          start_async(socket, :forecast, fn -> fetch_forecast() end)

          def handle_async(:forecast, {:ok, forecast}, socket), do: ...
      """
    ]

  @doc false
  @impl Credo.Check
  def run(%SourceFile{} = source_file, params) do
    ctx = Context.build(source_file, params, __MODULE__)
    result = Credo.Code.prewalk(source_file, &walk/2, ctx)
    result.issues
  end

  defp walk({:defmodule, _, [_name, [do: body]]} = ast, ctx) do
    case handled(body) do
      {:ok, names} ->
        {_body, starts} = Macro.prewalk(body, [], &collect_start/2)

        ctx =
          for {name, meta} <- Enum.reverse(starts),
              name not in names,
              reduce: ctx,
              do: (ctx -> put_issue(ctx, issue_for(ctx, name, meta)))

        {ast, ctx}

      :catch_all ->
        {ast, ctx}
    end
  end

  defp walk(ast, ctx), do: {ast, ctx}

  defp handled(body) do
    body
    |> statements()
    |> Enum.reduce_while({:ok, []}, fn statement, {:ok, names} ->
      case handled_name(statement) do
        nil -> {:cont, {:ok, names}}
        name when is_atom(name) -> {:cont, {:ok, [name | names]}}
        _pattern -> {:halt, :catch_all}
      end
    end)
  end

  defp statements({:__block__, _, statements}), do: statements
  defp statements(statement), do: [statement]

  defp handled_name({:def, _, [{:when, _, [head | _]} | _]}), do: handled_name({:def, [], [head]})
  defp handled_name({:def, _, [{:handle_async, _, [name, _result, _socket]} | _]}), do: name
  defp handled_name(_statement), do: nil

  defp collect_start({:|>, _, [_socket, {:start_async, meta, [name | _]}]} = node, starts),
    do: {node, add_start(starts, name, meta)}

  defp collect_start({:start_async, meta, [_socket, name | _]} = node, starts),
    do: {node, add_start(starts, name, meta)}

  defp collect_start(
         {{:., _, [{:__aliases__, _, [:Phoenix, :LiveView]}, :start_async]}, meta,
          [_socket, name | _]} = node,
         starts
       ),
       do: {node, add_start(starts, name, meta)}

  defp collect_start(node, starts), do: {node, starts}

  defp add_start(starts, name, meta) when is_atom(name), do: [{name, meta} | starts]
  defp add_start(starts, _name, _meta), do: starts

  defp issue_for(ctx, name, meta) do
    format_issue(ctx,
      message:
        "No `handle_async(#{inspect(name)}, ...)` clause receives this task's result, so the " <>
          "LiveView crashes when it finishes.",
      trigger: "start_async",
      line_no: meta[:line]
    )
  end
end
