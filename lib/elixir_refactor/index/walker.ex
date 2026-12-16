defmodule ElixirRefactor.Index.Walker do
  @moduledoc "Walks a syntax tree, handing each node to the first rule that knows it."

  alias ElixirRefactor.Index.Facts
  alias ElixirRefactor.Index.Rule
  alias ElixirRefactor.Index.Scope

  @doc "Adds the facts found in a file."
  @spec walk(Macro.t(), Scope.t(), Facts.t(), [module()]) :: Facts.t()
  def walk(ast, scope, facts, rules), do: ast |> visit(scope, facts, rules) |> elem(1)

  defp visit(node, scope, facts, rules) do
    walk = &visit(&1, &2, &3, rules)

    Enum.find_value(rules, fn rule ->
      case rule.visit(node, scope, facts, walk) do
        :skip -> nil
        result -> result
      end
    end) || children(node, scope, facts, walk)
  end

  defp children({:__block__, _, nodes}, scope, facts, walk),
    do: Rule.sequence(nodes, scope, facts, walk)

  defp children({callee, _, args}, scope, facts, walk) when is_list(args),
    do: {scope, Rule.isolated([callee | args], scope, facts, walk)}

  defp children({left, right}, scope, facts, walk),
    do: {scope, Rule.isolated([left, right], scope, facts, walk)}

  defp children(nodes, scope, facts, walk) when is_list(nodes),
    do: {scope, Rule.isolated(nodes, scope, facts, walk)}

  defp children(_node, scope, facts, _walk), do: {scope, facts}
end
