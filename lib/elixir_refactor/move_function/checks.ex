defmodule ElixirRefactor.MoveFunction.Checks do
  @moduledoc "Finds the reasons why a function cannot be moved."

  alias ElixirRefactor.Function
  alias ElixirRefactor.Index.Definition
  alias ElixirRefactor.Index.Resolver
  alias ElixirRefactor.MoveFunction.Move
  alias ElixirRefactor.Names
  alias ElixirRefactor.Templates

  @doc "Refuses with all reasons at once."
  @spec run(Move.t()) :: :ok | {:error, String.t()}
  def run(move) do
    [
      &kind/1,
      &place/1,
      &existing/1,
      &imported/1,
      &callback/1,
      &calls/1,
      &shared/1,
      &attributes/1,
      &types/1
    ]
    |> Enum.flat_map(& &1.(move))
    |> Enum.uniq()
    |> case do
      [] ->
        :ok

      reasons ->
        {:error, "Cannot #{title(move)}:\n" <> Enum.map_join(reasons, "\n", &"  - #{&1}")}
    end
  end

  defp title(move) do
    {first, rest} = move |> Move.title() |> String.split_at(1)
    String.downcase(first) <> rest
  end

  defp kind(%{function: function}) do
    cond do
      Function.macro?(function) -> ["it is a macro"]
      Function.private?(function) -> ["it is private"]
      Macro.classify_atom(function.name) != :identifier -> ["its name is not an ordinary one"]
      true -> []
    end
  end

  defp place(%{target: nil} = move) do
    if is_map_key(move.project.files, move.target_path),
      do: ["#{move.target_path} already exists, but does not define the module"],
      else: []
  end

  defp place(%{target: target, target_name: name} = move) do
    cond do
      name == move.source.name -> ["it is already in #{Names.format(name)}"]
      target.kind != :defmodule -> ["#{Names.format(name)} is a #{describe(target.kind)}"]
      single_line?(target) -> ["#{Names.format(name)} has no do ... end block over several lines"]
      true -> []
    end
  end

  defp describe(:defprotocol), do: "protocol"
  defp describe(:defimpl), do: "protocol implementation"

  defp single_line?(%{body: nil}), do: true
  defp single_line?(%{body: {{from, _}, {to, _}}}), do: from == to

  defp existing(%{target_name: name, source: %{name: name}}), do: []

  defp existing(move) do
    for definition <- move.project.index.definitions,
        definition.module == move.target_name,
        signatures(move) |> Enum.any?(fn {n, a} -> Definition.covers?(definition, n, a) end),
        uniq: true,
        do:
          "#{Names.format(move.target_name)} already defines " <>
            Names.format_function({definition.name, definition.arity})
  end

  defp imported(%{target: nil}), do: []

  defp imported(move) do
    for directive <- move.target.scope.imports,
        directive.module != move.source.name,
        signature <- signatures(move),
        Resolver.provides?(move.project.index, directive, signature),
        do:
          "#{Names.format(move.target_name)} imports #{Names.format_function(signature)} from " <>
            Names.format(directive.module)
  end

  defp signatures(move), do: move |> Move.functions() |> Enum.flat_map(&Function.signatures/1)

  defp callback(move) do
    for %{name: :impl} = attribute <- Move.moved(move, :attributes),
        do: "it is a callback, because of @impl" <> at(attribute)
  end

  defp calls(move) do
    for call <- Move.moved(move, :calls),
        not call.scope.type,
        reason = dependency(move, call),
        do: "it uses #{reason}" <> at(call)
  end

  defp dependency(_move, %{name: :super, ref: nil}), do: "super"

  defp dependency(%{source: %{name: name}} = move, %{module: name, import: nil} = call) do
    function = Function.find(move.project.index, name, call.name, call.arity)

    cond do
      function == nil or Move.calls_moved?(move, call) -> nil
      Function.macro?(function) -> "the macro #{Function.format(function)}"
      Function.private?(function) -> "the private function #{Function.format(function)}"
      true -> nil
    end
  end

  defp dependency(_move, _call), do: nil

  defp shared(move) do
    for helper <- move.helpers, place <- remaining_uses(move, helper) do
      "the private function #{Function.format(helper)} is also used by code that stays" <> place
    end
  end

  defp remaining_uses(%{source: %{path: path}} = move, helper) do
    calls =
      for call <- Move.remaining(move, :calls), Function.called_by?(helper, call), do: at(call)

    templates =
      for line <- Templates.mentions(move.project, path, helper.name),
          not Move.inside?(move, %{scope: %{path: path}, range: {{line, 1}, {line, 1}}}),
          do: " (#{path}:#{line})"

    calls ++ templates
  end

  defp attributes(move) do
    for %{kind: :read} = attribute <- Move.moved(move, :attributes),
        do: "it uses the module attribute @#{attribute.name}" <> at(attribute)
  end

  defp types(move) do
    private =
      for %{kind: :typep} = type <- move.project.index.types,
          type.module == move.source.name,
          do: {type.name, type.arity}

    for %{scope: %{type: true}, ref: nil} = call <- Move.moved(move, :calls),
        {call.name, call.arity} in private,
        do:
          "it uses the private type #{Names.format_function({call.name, call.arity})}" <> at(call)
  end

  defp at(%{scope: %{path: path}, range: {{line, _}, _}}), do: " (#{path}:#{line})"
end
