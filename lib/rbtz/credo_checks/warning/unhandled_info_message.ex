defmodule Rbtz.CredoChecks.Warning.UnhandledInfoMessage do
  use Credo.Check,
    id: "RBTZ0088",
    base_priority: :high,
    category: :warning,
    explanations: [
      check: """
      Requires messages a process sends itself to have a matching
      `handle_info/2` clause, and PubSub subscribers to define
      `handle_info/2`.

      Only process modules are checked: LiveViews, GenServers, and modules
      that define `handle_info/2`. A LiveComponent or a helper module runs
      in its caller's process, so its `self()` is someone else.

      A message no clause matches crashes a LiveView (and is logged and
      dropped by a GenServer), but only when it arrives: after the timer
      fires, or when another user's action broadcasts. A typo in the
      message or a forgotten clause passes every test that doesn't wait
      for it.

      Checked sends: `send(self(), msg)`, `Process.send(self(), msg, _)`,
      `Process.send_after(self(), msg, _)`, and `:timer.send_interval/2`
      and `:timer.send_after/2`, when `msg` is an atom or a tuple tagged
      with an atom. A clause matches when its pattern has the same atom,
      or a tuple of the same size and tag; a variable matches anything.
      `Phoenix.PubSub.subscribe` and `Endpoint.subscribe` require the
      module to define `handle_info/2`.

      # Bad

          Process.send_after(self(), :tick, 1_000)

          def handle_info(:tock, socket), do: ...

      # Good

          Process.send_after(self(), :tick, 1_000)

          def handle_info(:tick, socket), do: ...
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
    statements = statements(body)
    patterns = Enum.flat_map(statements, &info_pattern/1)

    if patterns != [] or Enum.any?(statements, &process_use?/1) do
      {_body, sends} = Macro.prewalk(body, [], &collect_send/2)

      ctx =
        for {kind, name, msg, meta} <- Enum.reverse(sends),
            unhandled?(kind, msg, patterns),
            reduce: ctx,
            do: (ctx -> put_issue(ctx, issue_for(ctx, kind, name, msg, meta)))

      {ast, ctx}
    else
      {ast, ctx}
    end
  end

  defp walk(ast, ctx), do: {ast, ctx}

  defp statements({:__block__, _, statements}), do: statements
  defp statements(statement), do: [statement]

  defp process_use?({:use, _, [_module, :live_view]}), do: true
  defp process_use?({:use, _, [{:__aliases__, _, [:Phoenix, :LiveView]} | _]}), do: true
  defp process_use?({:use, _, [{:__aliases__, _, [:GenServer]} | _]}), do: true
  defp process_use?(_statement), do: false

  defp info_pattern({:def, _, [{:when, _, [head | _]} | _]}), do: info_pattern({:def, [], [head]})
  defp info_pattern({:def, _, [{:handle_info, _, [pattern, _state]} | _]}), do: [pattern]
  defp info_pattern(_statement), do: []

  defp collect_send({:send, meta, [{:self, _, []}, msg]} = node, sends),
    do: {node, [{:send, "send", msg, meta} | sends]}

  defp collect_send(
         {{:., _, [{:__aliases__, _, [:Process]}, fun]}, meta, [{:self, _, []}, msg | _]} = node,
         sends
       )
       when fun in [:send, :send_after],
       do: {node, [{:send, "Process.#{fun}", msg, meta} | sends]}

  defp collect_send({{:., _, [:timer, fun]}, meta, [_time, msg]} = node, sends)
       when fun in [:send_interval, :send_after],
       do: {node, [{:send, ":timer.#{fun}", msg, meta} | sends]}

  defp collect_send({{:., _, [{:__aliases__, _, parts}, :subscribe]}, meta, _} = node, sends) do
    if parts == [:Phoenix, :PubSub] or List.last(parts) == :Endpoint,
      do:
        {node,
         [
           {:subscribe, Enum.map_join(parts, ".", &Atom.to_string/1) <> ".subscribe", nil, meta}
           | sends
         ]},
      else: {node, sends}
  end

  defp collect_send(node, sends), do: {node, sends}

  defp unhandled?(:subscribe, _msg, patterns), do: patterns == []

  defp unhandled?(:send, msg, patterns) do
    case shape(msg) do
      nil -> false
      shape -> not Enum.any?(patterns, &matches?(shape, &1))
    end
  end

  defp shape(atom) when is_atom(atom), do: {:atom, atom}
  defp shape({tag, _}) when is_atom(tag), do: {:tuple, tag, 2}

  defp shape({:{}, _, [tag | _] = elements}) when is_atom(tag),
    do: {:tuple, tag, length(elements)}

  defp shape(_msg), do: nil

  defp matches?(shape, {:=, _, [left, right]}),
    do: matches?(shape, left) or matches?(shape, right)

  defp matches?(shape, pattern), do: var?(pattern) or same_shape?(shape, pattern)

  defp same_shape?({:atom, atom}, pattern), do: pattern == atom
  defp same_shape?({:tuple, tag, 2}, {first, _}), do: tag_matches?(tag, first)

  defp same_shape?({:tuple, tag, size}, {:{}, _, [first | _] = elements}),
    do: length(elements) == size and tag_matches?(tag, first)

  defp same_shape?(_shape, _pattern), do: false

  defp tag_matches?(tag, first), do: var?(first) or first == tag

  defp var?({name, meta, context}), do: is_atom(name) and is_list(meta) and is_atom(context)
  defp var?(_ast), do: false

  defp issue_for(ctx, :subscribe, name, _msg, meta) do
    format_issue(ctx,
      message:
        "This module subscribes to PubSub but defines no `handle_info/2`, so the first broadcast crashes it.",
      trigger: name,
      line_no: meta[:line]
    )
  end

  defp issue_for(ctx, :send, name, msg, meta) do
    format_issue(ctx,
      message:
        "No `handle_info/2` clause matches `#{Macro.to_string(msg)}`, sent to self here. " <>
          "It crashes a LiveView (a GenServer logs and drops it) when it arrives.",
      trigger: name,
      line_no: meta[:line]
    )
  end
end
