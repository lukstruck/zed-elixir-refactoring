defmodule ElixirRefactor.MoveFunction.MovedCode.UnknownCalls do
  @moduledoc "Deals with calls in the moved code to functions from outside the project."
  @behaviour ElixirRefactor.MoveFunction.MovedCode.Adaptation

  alias ElixirRefactor.Index.Resolver
  alias ElixirRefactor.MoveFunction.Move
  alias ElixirRefactor.MoveFunction.MovedCode.Adaptation
  alias ElixirRefactor.Names

  @impl true
  def run(%{move: move} = adaptation) do
    for(call <- Move.moved(move, :calls), unknown?(call), do: call)
    |> Enum.reduce(adaptation, &adapt/2)
  end

  defp unknown?(call) do
    call.module == nil and not call.scope.type and not call.scope.quoted and
      not Resolver.built_in?(call.name, call.arity)
  end

  defp adapt(call, %{move: move} = adaptation) do
    case Enum.filter(call.scope.imports, &opaque?(&1, move)) do
      [] -> warn(adaptation, call)
      imports -> imports |> Enum.reverse() |> Enum.reduce(adaptation, &bring/2)
    end
  end

  # An import that may provide anything.
  defp opaque?(directive, move),
    do: directive.only == nil and not Resolver.known?(move.project.index, directive.module)

  defp bring(directive, %{move: move, surroundings: %{scope: scope}} = adaptation) do
    if Move.inside?(move, directive) or
         Enum.any?(scope.imports, &(&1.module == directive.module and &1.only == nil)),
       do: adaptation,
       else: Adaptation.add(adaptation, directive)
  end

  defp warn(%{move: move, surroundings: %{scope: scope}} = adaptation, call) do
    function = Names.format_function({call.name, call.arity})
    target = Names.format(move.target_name)
    used = for %{kind: :use, module: module} <- scope.requires, do: module

    case Enum.filter(call.scope.requires, &(&1.kind == :use)) do
      [] ->
        Adaptation.warn(adaptation, call, "#{function} was not found, so #{target} may lack it")

      uses ->
        missing = for %{module: module} <- Enum.reverse(uses), module not in used, do: module
        names = Enum.map_join(missing, " or ", &"`use #{Names.format(&1)}`")

        if missing == [],
          do: adaptation,
          else:
            Adaptation.warn(
              adaptation,
              call,
              "#{function} may come from #{names}, which #{target} does not have"
            )
    end
  end
end
