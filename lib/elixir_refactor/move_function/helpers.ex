defmodule ElixirRefactor.MoveFunction.Helpers do
  @moduledoc "Finds the private functions that a moved function depends on."

  alias ElixirRefactor.Function
  alias ElixirRefactor.MoveFunction.Move

  @doc "Adds all private functions that the moved code uses, directly or through others."
  @spec add(Move.t()) :: {:ok, Move.t()} | {:error, String.t()}
  def add(move) do
    case needed(move) do
      [] -> {:ok, move}
      functions -> with {:ok, move} <- add_all(functions, move), do: add(move)
    end
  end

  defp needed(%{source: %{name: source}} = move) do
    for %{module: ^source, import: nil, scope: %{type: false}} = call <- Move.moved(move, :calls),
        function = Function.find(move.project.index, source, call.name, call.arity),
        function.kind == :defp and function not in Move.functions(move),
        uniq: true,
        do: function
  end

  defp add_all(functions, move) do
    Enum.reduce_while(functions, {:ok, move}, fn function, {:ok, move} ->
      case Move.locate(move.project, move.source, function) do
        {:ok, ranges} -> {:cont, {:ok, Move.add_helper(move, function, ranges)}}
        error -> {:halt, error}
      end
    end)
  end
end
