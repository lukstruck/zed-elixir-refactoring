defmodule ElixirRefactor.Index.Rules.Calls do
  @moduledoc "Function calls, captures, `apply` and `{module, function, args}` tuples."
  @behaviour ElixirRefactor.Index.Rule

  alias ElixirRefactor.Index.Call
  alias ElixirRefactor.Index.Facts
  alias ElixirRefactor.Index.Rule
  alias ElixirRefactor.Index.Rules.References
  alias ElixirRefactor.Syntax

  # Syntax that looks like a call in the tree.
  @special ~w(__block__ __aliases__ fn -> %{} {} % <<>> when :: ^ = . & | \\ unquote
              unquote_splicing)a

  @impl true
  def visit({:&, _, [{:/, _, [target, {:__block__, _, [arity]}]}]} = node, scope, facts, walk)
      when is_integer(arity) do
    {target, args} =
      case target do
        {{:., _, [module, _]}, _, []} -> {target, [module]}
        {name, meta, context} when not is_list(context) -> {{name, meta, []}, []}
        _ -> {nil, [target]}
      end

    {scope,
     args
     |> Rule.isolated(scope, facts, walk)
     |> add_call(target, node, scope, arity: arity, form: :capture)}
  end

  def visit({:|>, _, [left, right]}, scope, facts, walk) do
    facts = Rule.isolated([left], scope, facts, walk)
    {scope, call(right, 1, scope, facts, walk)}
  end

  def visit({:{}, _, [module, function, args]} = node, scope, facts, walk) do
    facts = Rule.isolated([module, function, args], scope, facts, walk)
    {scope, add_mfa(facts, node, module, function, args, scope)}
  end

  def visit({:apply, _, [module, function, args]} = node, scope, facts, walk) do
    facts = Rule.isolated([module, function, args], scope, facts, walk)
    {scope, add_mfa(facts, node, module, function, args, scope)}
  end

  def visit({name, _, args} = node, scope, facts, walk)
      when name not in @special and is_list(args),
      do: {scope, call(node, 0, scope, facts, walk)}

  def visit(_node, _scope, _facts, _walk), do: :skip

  # `x |> f` calls f/1, though `f` alone is a variable.
  defp call({name, meta, context}, 1, scope, facts, _walk)
       when is_atom(name) and is_atom(context) and name not in @special do
    node = {name, meta, []}
    add_call(facts, node, node, scope, arity: 1, form: :call, bare: true)
  end

  defp call({{:., _, [module, name]}, meta, args} = node, piped, scope, facts, walk)
       when is_atom(name) and is_list(args) do
    fields = [arity: length(args) + piped, form: :call, bare: meta[:no_parens] == true]
    [module | args] |> Rule.isolated(scope, facts, walk) |> add_call(node, node, scope, fields)
  end

  defp call({name, _, args} = node, piped, scope, facts, walk)
       when is_atom(name) and name not in @special and is_list(args) do
    args
    |> Rule.isolated(scope, facts, walk)
    |> add_call(node, node, scope, arity: length(args) + piped, form: :call)
  end

  defp call({callee, _, args}, _piped, scope, facts, walk)
       when is_tuple(callee) and is_list(args),
       do: Rule.isolated([callee | args], scope, facts, walk)

  defp call(node, _piped, scope, facts, walk), do: Rule.isolated([node], scope, facts, walk)

  defp add_call(facts, {{:., _, [module, name]}, meta, _}, node, scope, fields)
       when is_atom(name) do
    ref = References.build(module, scope)

    # Without parentheses, `x.f` reads a field.
    if ref != nil or fields[:form] == :capture or meta[:no_parens] != true do
      add(facts, node, scope, [
        {:module, if(ref, do: ref.module, else: :dynamic)},
        {:ref, ref},
        {:name, name},
        {:name_range, Syntax.name_range(meta, name)} | fields
      ])
    else
      facts
    end
  end

  defp add_call(facts, {name, meta, _}, node, scope, fields) when is_atom(name),
    do:
      add(facts, node, scope, [
        {:name, name},
        {:name_range, Syntax.name_range(meta, name)} | fields
      ])

  defp add_call(facts, _target, _node, _scope, _fields), do: facts

  defp add_mfa(facts, node, module, {:__block__, meta, [name]}, {:__block__, _, [args]}, scope)
       when is_atom(name) and is_list(args) do
    ref = References.build(module, scope)

    if ref != nil or match?({:apply, _, _}, node) do
      add(facts, node, scope,
        module: if(ref, do: ref.module, else: :dynamic),
        ref: ref,
        name: name,
        name_range: Syntax.name_range(meta, inspect(name)),
        arity: length(args),
        form: :mfa
      )
    else
      facts
    end
  end

  defp add_mfa(facts, _node, _module, _function, _args, _scope), do: facts

  defp add(facts, node, scope, fields) do
    # Calls without parentheses were variables, and have no range as calls.
    range = Syntax.range(node) || fields[:name_range]
    Facts.add(facts, :calls, struct!(%Call{range: range, scope: scope}, fields))
  end
end
