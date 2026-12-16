defmodule ElixirRefactor.MoveFunction.UnusedDirectives do
  @moduledoc """
  Removes the aliases and imports that only the moved code and its former callers used.

  Goes last, when it is known which names are gone.
  """
  @behaviour ElixirRefactor.MoveFunction.Step

  alias ElixirRefactor.Draft
  alias ElixirRefactor.MoveFunction.Move
  alias ElixirRefactor.Templates

  @impl true
  def run(draft, move) do
    draft = move |> Move.moved(:module_refs) |> Enum.reduce(draft, &Draft.release(&2, &1))
    draft |> trim_imports(move) |> drop_aliases(move, MapSet.new())
  end

  defp trim_imports(draft, move) do
    remaining = move |> Move.remaining(:calls) |> Enum.group_by(&import_id/1)

    move
    |> Move.moved(:calls)
    |> Enum.filter(&(&1.import && not Move.inside?(move, &1.import)))
    |> Enum.reject(&(&1.module == move.source.name))
    |> Enum.group_by(& &1.import)
    |> Enum.reduce(draft, fn {directive, calls}, draft ->
      used = signatures(Map.get(remaining, directive.id, []))

      unused =
        for {name, _} = signature <- signatures(calls),
            signature not in used,
            Templates.mentions(move.project, directive.scope.path, name) == [],
            do: signature

      trim(draft, move, directive, unused, used)
    end)
  end

  defp import_id(call), do: call.import && call.import.id
  defp signatures(calls), do: calls |> Enum.map(&{&1.name, &1.arity}) |> Enum.uniq()

  defp trim(draft, _move, _directive, [], _used), do: draft

  defp trim(draft, move, %{only: only} = directive, unused, _used) when is_list(only) do
    case only -- unused do
      [] -> drop(draft, move, directive)
      kept -> Draft.change(draft, directive, {:only, kept})
    end
  end

  defp trim(draft, move, directive, _unused, []), do: drop(draft, move, directive)
  defp trim(draft, _move, _directive, _unused, _used), do: draft

  # Names in a dropped alias may be the last use of another one.
  defp drop_aliases(draft, move, dropped) do
    {gone, remaining} =
      Enum.split_with(move.project.index.module_refs, &Draft.released?(draft, &1))

    used = MapSet.new(remaining, & &1.via)
    candidates = for ref <- gone, ref.via not in used, ref.via not in dropped, do: ref.via

    move.project.index.directives
    |> Enum.filter(&(&1.kind == :alias and &1.id in candidates and unused?(&1, move)))
    |> case do
      [] ->
        draft

      directives ->
        directives
        |> Enum.reduce(draft, &drop(&2, move, &1))
        |> drop_aliases(move, MapSet.union(dropped, MapSet.new(directives, & &1.id)))
    end
  end

  defp unused?(directive, move) do
    not Move.inside?(move, directive) and
      Templates.mentions(move.project, directive.scope.path, directive.as) == []
  end

  defp drop(draft, move, directive) do
    move.project.index.module_refs
    |> Enum.filter(&(&1.role in [{:directive, directive.id}, {:entry, directive.id}]))
    |> Enum.reduce(draft, &Draft.release(&2, &1))
    |> Draft.change(directive, :drop)
  end
end
