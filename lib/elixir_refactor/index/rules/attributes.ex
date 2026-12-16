defmodule ElixirRefactor.Index.Rules.Attributes do
  @moduledoc "Module attributes, including types, specs and docs."
  @behaviour ElixirRefactor.Index.Rule

  alias ElixirRefactor.Index.Attribute
  alias ElixirRefactor.Index.Definition
  alias ElixirRefactor.Index.Facts
  alias ElixirRefactor.Index.Rule
  alias ElixirRefactor.Index.Text
  alias ElixirRefactor.Syntax

  @types [:type, :typep, :opaque]
  @signatures [:spec, :callback, :macrocallback]
  @docs [:doc, :moduledoc, :typedoc]

  @impl true
  def visit({:@, _, [{name, _, [value]}]} = node, scope, facts, walk) when is_atom(name) do
    facts = add_attribute(facts, name, :write, node, scope)

    cond do
      name in @types or name in @signatures ->
        {scope, type(name, value, node, scope, facts, walk)}

      name in @docs ->
        {scope, facts |> add_doc(value, scope) |> isolated(value, scope, walk)}

      true ->
        {scope, isolated(facts, value, scope, walk)}
    end
  end

  def visit({:@, _, [{name, _, _}]} = node, scope, facts, _walk) when is_atom(name),
    do: {scope, add_attribute(facts, name, :read, node, scope)}

  def visit(_node, _scope, _facts, _walk), do: :skip

  defp isolated(facts, value, scope, walk), do: Rule.isolated([value], scope, facts, walk)

  defp add_attribute(facts, name, kind, node, scope) do
    attribute = %Attribute{name: name, kind: kind, range: Syntax.range(node), scope: scope}
    Facts.add(facts, :attributes, attribute)
  end

  defp add_doc(facts, value, scope),
    do: Facts.add(facts, :texts, %Text{kind: :doc, range: Syntax.range(value), scope: scope})

  defp type(kind, value, node, scope, facts, walk) do
    {signature, constraints} =
      case value do
        {:when, _, [signature, constraints]} -> {signature, [constraints]}
        signature -> {signature, []}
      end

    scope = %{scope | type: true}

    case signature do
      {:"::", _, [{name, meta, args}, result]} when is_atom(name) ->
        args = if is_list(args), do: args, else: []
        facts = Facts.add(facts, :types, build(kind, name, meta, length(args), node, scope))
        # The arguments of a type definition are variables.
        args = if kind in @types, do: [], else: args
        isolated(facts, with_parentheses(args ++ [result | constraints]), scope, walk)

      _ ->
        isolated(facts, with_parentheses([value]), scope, walk)
    end
  end

  defp build(kind, name, meta, arity, node, scope) do
    %Definition{
      module: scope.module,
      path: scope.path,
      kind: kind,
      name: name,
      arity: arity,
      min_arity: arity,
      name_range: Syntax.name_range(meta, name),
      range: Syntax.range(node)
    }
  end

  # In a type, `t` means `t()`.
  defp with_parentheses(nodes) do
    Macro.prewalk(nodes, fn
      {name, meta, context} when is_atom(name) and is_atom(context) and name != :__MODULE__ ->
        {name, meta, []}

      node ->
        node
    end)
  end
end
