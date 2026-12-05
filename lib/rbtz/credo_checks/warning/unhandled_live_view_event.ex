defmodule Rbtz.CredoChecks.Warning.UnhandledLiveViewEvent do
  use Credo.Check,
    id: "RBTZ0087",
    base_priority: :high,
    category: :warning,
    explanations: [
      check: ~S"""
      Requires every event a LiveView or LiveComponent template sends to
      itself to have a matching `handle_event/3` clause.

      An event nobody handles compiles fine and renders fine; it crashes
      the LiveView with a `FunctionClauseError` (or
      `UndefinedFunctionError`) only when someone clicks it, so a renamed
      event or a forgotten clause ships unnoticed.

      Events are the literal values of `phx-click`, `phx-submit`,
      `phx-change`, `phx-blur`, `phx-focus`, `phx-keydown`, `phx-keyup`,
      `phx-window-*`, `phx-click-away` and `phx-viewport-*`, and the
      literal event name of every `JS.push`. Templates are the module's
      `~H` sigils, its `embed_templates` files and its colocated
      `.html.heex`.

      In a LiveView, events without a `phx-target` (or `JS.push`
      `target:`) are checked. In a LiveComponent, events targeted at
      `@myself` are checked; the rest go to the parent LiveView. Modules
      with a non-literal `handle_event/3` clause (a catch-all) or an
      `attach_hook` are skipped, as are dynamic event names.

      # Bad

          <.button phx-click="clear">Clear</.button>

          def handle_event("clear_cart", _params, socket), do: ...

      # Good

          <.button phx-click="clear_cart">Clear</.button>

          def handle_event("clear_cart", _params, socket), do: ...
      """
    ]

  alias Rbtz.CredoChecks.HeexSource

  @event_attrs ~w(
    phx-click
    phx-submit
    phx-change
    phx-blur
    phx-focus
    phx-keydown
    phx-keyup
    phx-window-keydown
    phx-window-keyup
    phx-window-blur
    phx-window-focus
    phx-click-away
    phx-viewport-top
    phx-viewport-bottom
  )

  @doc false
  @impl Credo.Check
  def run(%SourceFile{} = source_file, params) do
    ast = SourceFile.ast(source_file)

    with {:ok, kind} <- live_kind(ast),
         {:ok, handled} <- handled_events(ast) do
      ctx = Context.build(source_file, params, __MODULE__)
      wanted = if kind == :live_view, do: nil, else: "@myself"

      issues =
        for {heex, line_fn} <- HeexSource.templates(source_file),
            {offset, event, target} <- events(heex),
            target == wanted and event not in handled,
            do: issue_for(ctx, event, line_fn.(offset))

      Enum.uniq(issues)
    else
      :skip -> []
    end
  end

  defp live_kind(ast) do
    {_ast, kinds} = Macro.prewalk(ast, [], &collect_kind/2)

    cond do
      :live_component in kinds -> {:ok, :live_component}
      :live_view in kinds -> {:ok, :live_view}
      true -> :skip
    end
  end

  defp collect_kind({:use, _, [_module, kind]} = node, kinds)
       when kind in [:live_view, :live_component],
       do: {node, [kind | kinds]}

  defp collect_kind({:use, _, [{:__aliases__, _, [:Phoenix, :LiveView]} | _]} = node, kinds),
    do: {node, [:live_view | kinds]}

  defp collect_kind({:use, _, [{:__aliases__, _, [:Phoenix, :LiveComponent]} | _]} = node, kinds),
    do: {node, [:live_component | kinds]}

  defp collect_kind(node, kinds), do: {node, kinds}

  defp handled_events(ast) do
    {_ast, result} = Macro.prewalk(ast, {:ok, []}, &collect_handled/2)
    result
  end

  defp collect_handled(node, :skip), do: {node, :skip}
  defp collect_handled({:attach_hook, _, args} = node, _acc) when is_list(args), do: {node, :skip}

  defp collect_handled({:def, _, [head | _]} = node, {:ok, events} = acc) do
    case unguarded(head) do
      {:handle_event, _, [event, _params, _socket]} when is_binary(event) ->
        {node, {:ok, [event | events]}}

      {:handle_event, _, [_event, _params, _socket]} ->
        {node, :skip}

      _ ->
        {node, acc}
    end
  end

  defp collect_handled(node, acc), do: {node, acc}

  defp unguarded({:when, _, [head | _]}), do: head
  defp unguarded(head), do: head

  defp events(heex), do: heex |> scan(0, []) |> Enum.reverse()

  defp scan(<<"<!--", rest::binary>>, line, acc), do: skip_past(rest, "-->", line, acc)
  defp scan(<<"<%", rest::binary>>, line, acc), do: skip_past(rest, "%>", line, acc)

  defp scan(<<"<", c, _::binary>> = bin, line, acc)
       when c in ?a..?z or c in ?A..?Z or c in [?., ?:] do
    [_tag, rest] = Regex.run(~r/\A<[^\s>\/]+(.*)\z/s, bin)

    case attrs(rest, 0, []) do
      {:ok, attrs, rest, newlines} -> scan(rest, line + newlines, tag_events(attrs, line) ++ acc)
      :unterminated -> acc
    end
  end

  defp scan(<<"{", rest::binary>>, line, acc) do
    case HeexSource.capture_interpolation(rest) do
      {:ok, code} -> scan(drop(rest, code, 1), line + HeexSource.count_newlines(code), acc)
      :unterminated -> acc
    end
  end

  defp scan(<<"\n", rest::binary>>, line, acc), do: scan(rest, line + 1, acc)
  defp scan(<<_, rest::binary>>, line, acc), do: scan(rest, line, acc)
  defp scan(<<>>, _line, acc), do: acc

  defp skip_past(bin, terminator, line, acc) do
    case :binary.split(bin, terminator) do
      [skipped, rest] -> scan(rest, line + HeexSource.count_newlines(skipped), acc)
      [_unterminated] -> acc
    end
  end

  defp attrs(<<"\n", rest::binary>>, nl, attrs), do: attrs(rest, nl + 1, attrs)
  defp attrs(<<c, rest::binary>>, nl, attrs) when c in [?\s, ?\t, ?\r], do: attrs(rest, nl, attrs)
  defp attrs(<<">", rest::binary>>, nl, attrs), do: {:ok, attrs, rest, nl}
  defp attrs(<<"/>", rest::binary>>, nl, attrs), do: {:ok, attrs, rest, nl}

  defp attrs(<<"{", rest::binary>>, nl, attrs) do
    case HeexSource.capture_interpolation(rest) do
      {:ok, code} ->
        attrs(drop(rest, code, 1), nl + HeexSource.count_newlines(code), [
          {nil, {:expr, code}} | attrs
        ])

      :unterminated ->
        :unterminated
    end
  end

  defp attrs(<<>>, _nl, _attrs), do: :unterminated

  defp attrs(bin, nl, attrs) do
    [name, rest] = Regex.run(~r/\A([^\s=>\/{]+)(.*)\z/s, bin, capture: :all_but_first)

    case value(rest) do
      {:ok, value, rest, newlines} -> attrs(rest, nl + newlines, [{name, value} | attrs])
      :unterminated -> :unterminated
    end
  end

  defp value(<<"=\"", rest::binary>>), do: quoted(rest)

  defp value(<<"={", rest::binary>>) do
    case HeexSource.capture_interpolation(rest) do
      {:ok, code} -> {:ok, {:expr, code}, drop(rest, code, 1), HeexSource.count_newlines(code)}
      :unterminated -> :unterminated
    end
  end

  defp value(rest), do: {:ok, true, rest, 0}

  defp quoted(bin) do
    case :binary.split(bin, "\"") do
      [string, rest] -> {:ok, {:string, string}, rest, HeexSource.count_newlines(string)}
      [_unterminated] -> :unterminated
    end
  end

  defp drop(bin, code, extra),
    do: binary_part(bin, byte_size(code) + extra, byte_size(bin) - byte_size(code) - extra)

  defp tag_events(attrs, line) do
    target = attrs |> List.keyfind("phx-target", 0) |> target()

    for {name, value} <- attrs,
        {event, event_target} <- attr_events(name, value, target),
        do: {line, event, event_target}
  end

  defp target({"phx-target", {:string, selector}}), do: selector
  defp target({"phx-target", {:expr, code}}), do: String.trim(code)
  defp target(nil), do: nil

  defp attr_events(name, {:string, event}, target) when name in @event_attrs,
    do: [{event, target}]

  defp attr_events(_name, {:expr, code}, target) do
    case Code.string_to_quoted(code) do
      {:ok, ast} -> pushes(ast, target)
      {:error, _} -> []
    end
  end

  defp attr_events(_name, _value, _target), do: []

  defp pushes(ast, target) do
    {_ast, events} =
      Macro.prewalk(ast, [], fn
        {{:., _, [{:__aliases__, _, [:JS]}, :push]}, _, args} = node, events ->
          {node, push_event(args, target) ++ events}

        node, events ->
          {node, events}
      end)

    events
  end

  defp push_event(args, target) do
    case Enum.find(args, &is_binary/1) do
      nil -> []
      event -> [{event, push_target(List.last(args), target)}]
    end
  end

  defp push_target(opts, target) when is_list(opts) do
    case Keyword.fetch(opts, :target) do
      {:ok, push_target} -> Macro.to_string(push_target)
      :error -> target
    end
  end

  defp push_target(_last, target), do: target

  defp issue_for(ctx, event, line_no) do
    format_issue(ctx,
      message:
        "No `handle_event(\"#{event}\", ...)` clause handles this event, so triggering it " <>
          "crashes the LiveView. Add the clause or fix the event name.",
      trigger: event,
      line_no: line_no
    )
  end
end
