defmodule ElixirRefactor.Index.Rules.Directives do
  @moduledoc "`alias`, `import`, `require` and `use`."
  @behaviour ElixirRefactor.Index.Rule

  alias ElixirRefactor.Index.Directive
  alias ElixirRefactor.Index.Facts
  alias ElixirRefactor.Index.Rule
  alias ElixirRefactor.Index.Rules.References
  alias ElixirRefactor.Index.Scope
  alias ElixirRefactor.Syntax

  @kinds [:alias, :import, :require, :use]

  @impl true
  def visit({kind, _, [{{:., _, [prefix, :{}]}, _, entries} | _]} = node, scope, facts, _walk)
      when kind in @kinds do
    {module, _} = Scope.resolve(scope, prefix)
    facts = add_ref(facts, References.build(prefix, scope, {:prefix, kind}))

    Enum.reduce(entries, {scope, facts}, fn {:__aliases__, meta, segments} = entry, acc ->
      directive = module |> Scope.join(segments) |> build(meta, node, scope)
      ref = References.build(entry, scope, {:entry, directive.id})
      add(%{directive | entry: entry}, %{ref | module: directive.module, via: nil}, acc)
    end)
  end

  def visit({kind, meta, [target | rest]} = node, scope, facts, walk) when kind in @kinds do
    {module, _} = Scope.resolve(scope, target)
    facts = rest |> without_as(kind) |> Rule.isolated(scope, facts, walk)

    if module do
      directive = module |> build(meta, node, scope) |> with_options(List.first(rest))
      ref = References.build(target, scope, {:directive, directive.id})
      add(directive, ref, {scope, facts})
    else
      {scope, Rule.isolated([target], scope, facts, walk)}
    end
  end

  def visit(_node, _scope, _facts, _walk), do: :skip

  # The new name does not refer to a module of that name.
  defp without_as([opts], kind) when is_list(opts) and kind in [:alias, :require],
    do: [Enum.reject(opts, &match?({{:__block__, _, [:as]}, _}, &1))]

  defp without_as(rest, _kind), do: rest

  defp build(module, meta, {kind, _, _} = node, scope) do
    {line, column} = Syntax.position(meta)

    %Directive{
      id: {scope.path, line, column},
      kind: kind,
      module: module,
      as: if(is_list(module), do: List.last(module)),
      node: node,
      range: Syntax.range(node),
      scope: scope
    }
  end

  defp with_options(directive, opts) do
    directive = %{directive | only: names(opts, :only), except: names(opts, :except)}

    case Syntax.option(opts, :as) do
      {:__aliases__, _, [as]} -> %{directive | as: as, explicit_as: true}
      _ -> directive
    end
  end

  defp names(opts, key) do
    case Syntax.option(opts, key) do
      nil ->
        nil

      {:__block__, _, [list]} when is_list(list) ->
        for {{:__block__, _, [name]}, {:__block__, _, [arity]}} <- list, do: {name, arity}

      # `only: :functions` and the like
      _ ->
        if key == :except, do: [], else: nil
    end
  end

  defp add(directive, ref, {scope, facts}) do
    {Scope.add(scope, directive), facts |> Facts.add(:directives, directive) |> add_ref(ref)}
  end

  defp add_ref(facts, nil), do: facts
  defp add_ref(facts, %{written: []}), do: facts
  defp add_ref(facts, ref), do: Facts.add(facts, :module_refs, ref)
end
