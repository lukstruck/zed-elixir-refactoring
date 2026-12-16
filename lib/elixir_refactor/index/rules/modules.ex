defmodule ElixirRefactor.Index.Rules.Modules do
  @moduledoc "Module, protocol and implementation definitions."
  @behaviour ElixirRefactor.Index.Rule

  alias ElixirRefactor.Index.Facts
  alias ElixirRefactor.Index.ModuleDefinition
  alias ElixirRefactor.Index.Rule
  alias ElixirRefactor.Index.Rules.References
  alias ElixirRefactor.Index.Scope
  alias ElixirRefactor.Syntax

  @impl true
  def visit({kind, _, [name, body]} = node, scope, facts, walk)
      when kind in [:defmodule, :defprotocol] do
    {module, outer} = Scope.define(scope, name)
    facts = add_name(facts, References.build(name, scope, :definition), module)
    {outer, body(node, body, module, scope, facts, walk)}
  end

  def visit({:defimpl, _, [protocol, opts | rest]} = node, scope, facts, walk) do
    target = Syntax.option(opts, :for)
    facts = Rule.isolated([protocol | List.wrap(target)], scope, facts, walk)
    {protocol, _} = Scope.resolve(scope, protocol)
    {target, _} = if target, do: Scope.resolve(scope, target), else: {scope.module, nil}
    module = if is_list(protocol) and is_list(target), do: protocol ++ target

    {scope, body(node, List.first(rest, opts), module, scope, facts, walk)}
  end

  def visit(_node, _scope, _facts, _walk), do: :skip

  defp add_name(facts, %{written: [_ | _]} = ref, module),
    do: Facts.add(facts, :module_refs, %{ref | module: module, via: nil})

  defp add_name(facts, _ref, _module), do: facts

  defp body({kind, meta, _} = node, body, module, outer, facts, walk) do
    forms = body |> Syntax.option(:do) |> Syntax.expressions()
    inner = %{outer | module: module, function: nil}
    {inner, facts} = Rule.sequence(forms, inner, facts, walk)

    if outer.quoted do
      facts
    else
      Facts.add(facts, :modules, %ModuleDefinition{
        name: module,
        kind: kind,
        path: outer.path,
        range: Syntax.range(node),
        body: if(meta[:end], do: {Syntax.position(meta[:do]), Syntax.position(meta[:end])}),
        scope: inner,
        outer: outer,
        forms: forms
      })
    end
  end
end
