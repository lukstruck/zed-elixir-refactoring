defmodule ElixirRefactor.MoveFunction.Step do
  @moduledoc "Contributes one kind of change to the move of a function."

  alias ElixirRefactor.Draft
  alias ElixirRefactor.MoveFunction.Move

  @callback run(Draft.t(), Move.t()) :: Draft.t()
end
