defmodule ElixirRefactor.Changeset do
  @moduledoc """
  The result of a refactoring: what to change, without having changed anything.

  This maps directly onto an LSP `WorkspaceEdit` with document changes. `renames` are applied
  after `edits`, so edits always refer to the original path.
  """

  alias ElixirRefactor.Edit

  defstruct title: "", edits: %{}, creates: %{}, renames: %{}, deletes: [], warnings: []

  @type path :: String.t()
  @type t :: %__MODULE__{
          title: String.t(),
          edits: %{path() => [Edit.t()]},
          creates: %{path() => String.t()},
          renames: %{path() => path()},
          deletes: [path()],
          warnings: [String.t()]
        }

  @spec empty?(t()) :: boolean()
  def empty?(changeset) do
    Enum.all?(changeset.edits, fn {_, edits} -> edits == [] end) and changeset.creates == %{} and
      changeset.renames == %{} and changeset.deletes == []
  end

  @doc "Returns all files as they are after the change."
  @spec apply(t(), %{path() => String.t()}) :: %{path() => String.t()}
  def apply(changeset, files) do
    files
    |> Map.drop(changeset.deletes)
    |> Map.new(fn {path, text} ->
      {Map.get(changeset.renames, path, path),
       Edit.apply_all(text, Map.get(changeset.edits, path, []))}
    end)
    |> Map.merge(changeset.creates)
  end
end
