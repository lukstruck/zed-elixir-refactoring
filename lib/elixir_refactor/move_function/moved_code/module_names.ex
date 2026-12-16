defmodule ElixirRefactor.MoveFunction.MovedCode.ModuleNames do
  @moduledoc "Makes module names in the moved code mean the same as before."
  @behaviour ElixirRefactor.MoveFunction.MovedCode.Adaptation

  alias ElixirRefactor.Edit
  alias ElixirRefactor.Index.ModuleRef
  alias ElixirRefactor.MoveFunction.Move
  alias ElixirRefactor.MoveFunction.MovedCode.Adaptation
  alias ElixirRefactor.Surroundings

  @impl true
  def run(%{move: move} = adaptation) do
    directives = Map.new(move.project.index.directives, &{&1.id, &1})
    # Names that disappear, or that are changed along with the call.
    handled = for call <- Move.moved(move, :calls), Move.reaches_target?(move, call), do: call.ref
    handled = for ref <- handled, ref != nil, into: MapSet.new(), do: ref.range

    move
    |> Move.moved(:module_refs)
    |> Enum.reject(&(&1.range in handled or keeps_meaning?(&1, move, directives)))
    |> Enum.reduce(adaptation, &rename(&1, directives[&1.via], &2))
  end

  defp keeps_meaning?(%{written: []}, _move, _directives), do: true
  defp keeps_meaning?(%{role: :definition}, _move, _directives), do: true
  # The prefix of the directive decides.
  defp keeps_meaning?(%{role: {:entry, _}}, _move, _directives), do: true

  defp keeps_meaning?(ref, move, directives) do
    # In quoted code, `__MODULE__` is the module that the code ends up in.
    (ref.scope.quoted and ModuleRef.self?(ref)) or
      (directives[ref.via] != nil and Move.inside?(move, directives[ref.via]))
  end

  defp rename(ref, directive, adaptation) do
    {name, surroundings} = Surroundings.name(adaptation.surroundings, ref, directive)
    Adaptation.edit(%{adaptation | surroundings: surroundings}, [Edit.new(ref.range, name)])
  end
end
