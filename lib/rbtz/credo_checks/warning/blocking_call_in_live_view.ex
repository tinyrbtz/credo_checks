defmodule Rbtz.CredoChecks.Warning.BlockingCallInLiveView do
  use Credo.Check,
    id: "RBTZ0085",
    base_priority: :high,
    category: :warning,
    param_defaults: [modules: ["Req"]],
    explanations: [
      check: """
      Forbids blocking calls in LiveView and LiveComponent callbacks:
      `mount/3`, `handle_params/3`, `handle_event/3`, `handle_info/2` and
      `update/2`.

      A LiveView is one process per page. While a callback waits on an
      HTTP request, a sleep, a `Task.await` or a `receive`, the page
      can't handle clicks, form changes or PubSub messages, and a slow
      upstream makes the whole page hang (and `mount` delays the first
      render). Run the work in `start_async/3` or `assign_async/3` and
      handle the result in `handle_async/3`.

      Flagged: `Process.sleep/1`, `:timer.sleep/1`, `Task.await/1,2`,
      `Task.await_many/1,2`, `receive` without `after`, and calls to the
      `modules:` param (full module names, default `["Req"]`; add your
      HTTP clients). Code inside the function given to `start_async`,
      `assign_async`, `stream_async`, `Task.async`, `Task.start`,
      `Task.Supervisor` or `spawn` runs in another process and is
      allowed.

      # Bad

          def handle_event("refresh", _params, socket) do
            {:noreply, assign(socket, weather: Req.get!(url).body)}
          end

      # Good

          def handle_event("refresh", _params, socket) do
            {:noreply, start_async(socket, :weather, fn -> Req.get!(url).body end)}
          end
      """,
      params: [
        modules: "Full names of modules whose calls block (HTTP clients and wrappers)."
      ]
    ]

  @callbacks [mount: 3, handle_params: 3, handle_event: 3, handle_info: 2, update: 2]
  @local_launchers [:start_async, :assign_async, :stream_async, :spawn, :spawn_link]
  @task_launchers [:async, :start, :start_link]

  @doc false
  @impl Credo.Check
  def run(%SourceFile{} = source_file, params) do
    ctx = Context.build(source_file, params, __MODULE__)
    clients = Params.get(params, :modules, __MODULE__)
    result = Credo.Code.prewalk(source_file, &walk(&1, &2, clients), ctx)
    result.issues
  end

  defp walk({:defmodule, _, [_name, [do: body]]} = ast, ctx, clients) do
    statements = module_statements(body)

    ctx =
      if Enum.any?(statements, &live_use?/1) do
        for {:def, _, [head, body]} <- statements,
            callback?(head),
            reduce: ctx,
            do: (ctx -> scan(body, clients, ctx))
      else
        ctx
      end

    {ast, ctx}
  end

  defp walk(ast, ctx, _clients), do: {ast, ctx}

  defp module_statements({:__block__, _, statements}), do: statements
  defp module_statements(statement), do: [statement]

  defp live_use?({:use, _, [_module, kind]}) when kind in [:live_view, :live_component],
    do: true

  defp live_use?({:use, _, [{:__aliases__, _, [:Phoenix, kind]} | _]})
       when kind in [:LiveView, :LiveComponent],
       do: true

  defp live_use?(_statement), do: false

  defp callback?({:when, _, [head | _]}), do: callback?(head)

  defp callback?({name, _, args}) when is_list(args),
    do: {name, length(args)} in @callbacks

  defp callback?(_head), do: false

  defp scan(body, clients, ctx) do
    {_body, ctx} =
      Macro.prewalk(body, ctx, fn node, ctx ->
        cond do
          launcher?(node) ->
            {without_functions(node), ctx}

          name = blocking(node, clients) ->
            {node, put_issue(ctx, issue_for(ctx, name, elem(node, 1)))}

          true ->
            {node, ctx}
        end
      end)

    ctx
  end

  defp launcher?({name, _, args}) when name in @local_launchers and is_list(args), do: true
  defp launcher?({{:., _, [{:__aliases__, _, [:Task]}, fun]}, _, _}), do: fun in @task_launchers
  defp launcher?({{:., _, [{:__aliases__, _, [:Task, :Supervisor]}, _]}, _, _}), do: true
  defp launcher?(_node), do: false

  defp without_functions({form, meta, args}),
    do: {form, meta, Enum.reject(args, &match?({:fn, _, _}, &1))}

  defp blocking({{:., _, [{:__aliases__, _, [:Process]}, :sleep]}, _, _}, _), do: "Process.sleep"
  defp blocking({{:., _, [:timer, :sleep]}, _, _}, _), do: ":timer.sleep"

  defp blocking({{:., _, [{:__aliases__, _, [:Task]}, fun]}, _, _}, _)
       when fun in [:await, :await_many],
       do: "Task.#{fun}"

  defp blocking({:receive, _, [opts]}, _) when is_list(opts),
    do: if(Keyword.has_key?(opts, :after), do: nil, else: "receive")

  defp blocking({{:., _, [{:__aliases__, _, parts}, fun]}, _, _}, clients) do
    module = Enum.map_join(parts, ".", &Atom.to_string/1)
    if module in clients, do: "#{module}.#{fun}"
  end

  defp blocking(_node, _clients), do: nil

  defp issue_for(ctx, name, meta) do
    format_issue(ctx,
      message:
        "`#{name}` blocks the LiveView process, so the page can't respond until it returns. " <>
          "Run it in `start_async/3` or `assign_async/3`.",
      trigger: name,
      line_no: meta[:line]
    )
  end
end
