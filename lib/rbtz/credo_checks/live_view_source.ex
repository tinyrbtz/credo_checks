defmodule Rbtz.CredoChecks.LiveViewSource do
  @moduledoc """
  Shared helper for Credo checks that only apply to LiveView and
  LiveComponent modules.
  """

  @doc """
  Returns `:live_component`, `:live_view` or `nil` for a source AST, from its
  `use MyAppWeb, :live_view` / `use Phoenix.LiveView` (or the component
  equivalents). A LiveComponent wins when a file has both.
  """
  def kind(ast) do
    {_ast, kinds} = Macro.prewalk(ast, [], &collect/2)

    cond do
      :live_component in kinds -> :live_component
      :live_view in kinds -> :live_view
      true -> nil
    end
  end

  defp collect({:use, _, [_module, kind]} = node, kinds)
       when kind in [:live_view, :live_component],
       do: {node, [kind | kinds]}

  defp collect({:use, _, [{:__aliases__, _, [:Phoenix, :LiveView]} | _]} = node, kinds),
    do: {node, [:live_view | kinds]}

  defp collect({:use, _, [{:__aliases__, _, [:Phoenix, :LiveComponent]} | _]} = node, kinds),
    do: {node, [:live_component | kinds]}

  defp collect(node, kinds), do: {node, kinds}
end
