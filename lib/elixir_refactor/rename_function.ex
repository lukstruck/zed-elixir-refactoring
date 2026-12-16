defmodule ElixirRefactor.RenameFunction do
  @moduledoc "Renames a function or macro with everything that refers to it."

  alias ElixirRefactor.Changeset
  alias ElixirRefactor.Draft
  alias ElixirRefactor.Function
  alias ElixirRefactor.Names
  alias ElixirRefactor.Project
  alias ElixirRefactor.RenameFunction.Calls
  alias ElixirRefactor.RenameFunction.Checks
  alias ElixirRefactor.RenameFunction.Definitions
  alias ElixirRefactor.RenameFunction.Imports
  alias ElixirRefactor.RenameFunction.Renaming
  alias ElixirRefactor.RenameFunction.Texts

  # Each implements `ElixirRefactor.RenameFunction.Step`.
  @steps [Definitions, Calls, Imports, Texts]

  @doc "Renames `function`, given as `name/arity`, of a module."
  @spec run(Project.t(), String.t(), String.t(), String.t()) ::
          {:ok, Changeset.t()} | {:error, String.t()}
  def run(project, module, function, new_name) do
    with {:ok, function} <- Function.fetch(project, module, function),
         renaming = %Renaming{project: project, function: function, name: new_name},
         :ok <- Checks.run(renaming) do
      title =
        "Rename #{Names.format(function.module)}.#{Function.format(function)} to #{new_name}"

      {:ok,
       @steps
       |> Enum.reduce(Draft.new(project), & &1.run(&2, renaming))
       |> Draft.to_changeset(title)}
    end
  end
end
