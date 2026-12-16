defmodule ElixirRefactor.RenameFunction.Renaming do
  @moduledoc "Which function gets which name."

  alias ElixirRefactor.Function
  alias ElixirRefactor.Index.Definition
  alias ElixirRefactor.Project

  @enforce_keys [:project, :function, :name]
  defstruct [:project, :function, :name]

  @type t :: %__MODULE__{project: Project.t(), function: Function.t(), name: String.t()}

  @doc "Returns the clauses and specs of the function."
  @spec definitions(t()) :: [Definition.t()]
  def definitions(%{project: %{index: index}, function: function}) do
    specs = Enum.filter(index.types, &(&1.kind == :spec))

    for definition <- index.definitions ++ specs,
        definition.module == function.module,
        Function.covers?(function, definition.name, definition.arity),
        do: definition
  end
end
