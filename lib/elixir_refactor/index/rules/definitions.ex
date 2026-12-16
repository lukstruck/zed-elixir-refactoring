defmodule ElixirRefactor.Index.Rules.Definitions do
  @moduledoc "Function and macro clauses."
  @behaviour ElixirRefactor.Index.Rule

  alias ElixirRefactor.Index.Call
  alias ElixirRefactor.Index.Definition
  alias ElixirRefactor.Index.Facts
  alias ElixirRefactor.Index.Rule
  alias ElixirRefactor.Index.Rules.References
  alias ElixirRefactor.Syntax

  @kinds [:def, :defp, :defmacro, :defmacrop, :defguard, :defguardp, :defdelegate]

  @impl true
  def visit(
        {kind, _, [head | rest]} = node,
        %{function: nil, module: module} = scope,
        facts,
        walk
      )
      when kind in @kinds and module != nil do
    {name, meta, args, guard} = Syntax.split_head(head)
    named? = is_atom(name) and name not in [nil, :unquote]
    arity = length(args)
    inner = %{scope | function: {if(named?, do: name), arity}}

    facts =
      if named? and not scope.quoted do
        facts
        |> Facts.add(:definitions, build(node, name, meta, args, scope))
        |> add_delegate(node, name, arity, List.first(rest), inner)
      else
        facts
      end

    {scope, Rule.isolated([args, guard, rest], inner, facts, walk)}
  end

  def visit(_node, _scope, _facts, _walk), do: :skip

  defp build({kind, _, _} = node, name, meta, args, scope) do
    arity = length(args)

    %Definition{
      module: scope.module,
      path: scope.path,
      kind: kind,
      name: name,
      arity: arity,
      min_arity: arity - Enum.count(args, &match?({:\\, _, _}, &1)),
      name_range: Syntax.name_range(meta, name),
      range: Syntax.range(node)
    }
  end

  defp add_delegate(facts, {:defdelegate, _, _} = node, name, arity, opts, scope) do
    {name, name_range} =
      case Syntax.option(opts, :as) do
        {:__block__, meta, [as]} when is_atom(as) -> {as, Syntax.name_range(meta, inspect(as))}
        _ -> {name, nil}
      end

    case References.build(Syntax.option(opts, :to), scope) do
      nil ->
        facts

      ref ->
        Facts.add(facts, :calls, %Call{
          module: ref.module,
          name: name,
          arity: arity,
          form: :delegate,
          ref: ref,
          name_range: name_range,
          range: Syntax.range(node),
          scope: scope
        })
    end
  end

  defp add_delegate(facts, _node, _name, _arity, _opts, _scope), do: facts
end
