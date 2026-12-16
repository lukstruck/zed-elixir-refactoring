defmodule ElixirRefactor.MoveFunction.MovedCode.Calls do
  @moduledoc "Makes calls in the moved code reach the same functions as before."
  @behaviour ElixirRefactor.MoveFunction.MovedCode.Adaptation

  alias ElixirRefactor.CallEdits
  alias ElixirRefactor.Index.ModuleRef
  alias ElixirRefactor.Index.Resolver
  alias ElixirRefactor.MoveFunction.Move
  alias ElixirRefactor.MoveFunction.MovedCode.Adaptation
  alias ElixirRefactor.Surroundings

  @impl true
  def run(%{move: move} = adaptation),
    do: move |> Move.moved(:calls) |> Enum.reduce(adaptation, &adapt/2)

  defp adapt(%{import: %{} = directive} = call, %{move: move} = adaptation) do
    if Move.inside?(move, directive),
      do: adaptation,
      else: adapt_imported(call, directive, adaptation)
  end

  defp adapt(%{ref: nil} = call, %{move: %{source: %{name: source}} = move} = adaptation) do
    if call.module == source and not Move.calls_moved?(move, call),
      do: qualify(adaptation, call, source),
      else: adaptation
  end

  defp adapt(%{ref: ref} = call, %{move: move} = adaptation) do
    cond do
      not Move.reaches_target?(move, call) -> bring_require(adaptation, call)
      ModuleRef.self?(ref) -> adaptation
      call.scope.quoted -> qualify(adaptation, call, move.target_name)
      true -> Adaptation.edit(adaptation, CallEdits.to_local(call))
    end
  end

  defp adapt_imported(call, directive, adaptation) do
    case Surroundings.import(adaptation.surroundings, directive, {call.name, call.arity}) do
      {:ok, surroundings} -> %{adaptation | surroundings: surroundings}
      :error -> adaptation |> qualify(call, call.module) |> bring_require(call)
    end
  end

  defp qualify(adaptation, call, module),
    do:
      Adaptation.edit(adaptation, CallEdits.to_remote(call, Adaptation.name(adaptation, module)))

  defp bring_require(%{move: move, surroundings: surroundings} = adaptation, call) do
    # An import implies a require, so there may be none to bring along.
    directive =
      Enum.find(call.scope.requires, &(&1.kind == :require and &1.module == call.module)) ||
        (call.import && %{call.import | kind: :require, except: nil})

    if directive == nil or Move.inside?(move, directive) or
         Surroundings.requires?(surroundings, call.module) or
         not Resolver.maybe_macro?(move.project.index, call),
       do: adaptation,
       else: Adaptation.add(adaptation, directive)
  end
end
