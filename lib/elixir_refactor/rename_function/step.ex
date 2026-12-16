defmodule ElixirRefactor.RenameFunction.Step do
  @moduledoc "Contributes one kind of change to the renaming of a function."

  alias ElixirRefactor.Draft
  alias ElixirRefactor.RenameFunction.Renaming

  @callback run(Draft.t(), Renaming.t()) :: Draft.t()
end
