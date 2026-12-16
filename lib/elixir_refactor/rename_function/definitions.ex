defmodule ElixirRefactor.RenameFunction.Definitions do
  @moduledoc "Renames clauses and specs."
  @behaviour ElixirRefactor.RenameFunction.Step

  alias ElixirRefactor.Draft
  alias ElixirRefactor.Edit
  alias ElixirRefactor.RenameFunction.Renaming

  @impl true
  def run(draft, renaming) do
    for definition <- Renaming.definitions(renaming), reduce: draft do
      draft ->
        Draft.edit(draft, definition.path, Edit.new(definition.name_range, renaming.name))
    end
  end
end
