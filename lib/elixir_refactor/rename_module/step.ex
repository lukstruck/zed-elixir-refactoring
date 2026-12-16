defmodule ElixirRefactor.RenameModule.Step do
  @moduledoc "Contributes one kind of change to the renaming of a module."

  alias ElixirRefactor.Draft
  alias ElixirRefactor.RenameModule.Renaming

  @callback run(Draft.t(), Renaming.t()) :: Draft.t()
end
