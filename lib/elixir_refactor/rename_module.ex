defmodule ElixirRefactor.RenameModule do
  @moduledoc """
  Renames a module, or moves it to another namespace.

  Modules below it follow, as does its test.
  """

  alias ElixirRefactor.Changeset
  alias ElixirRefactor.Draft
  alias ElixirRefactor.Names
  alias ElixirRefactor.Project
  alias ElixirRefactor.RenameModule.Checks
  alias ElixirRefactor.RenameModule.Files
  alias ElixirRefactor.RenameModule.References
  alias ElixirRefactor.RenameModule.Renaming
  alias ElixirRefactor.RenameModule.Texts

  # Each implements `ElixirRefactor.RenameModule.Step`.
  @steps [References, Texts, Files]

  @spec run(Project.t(), String.t(), String.t()) :: {:ok, Changeset.t()} | {:error, String.t()}
  def run(project, old, new) do
    with {:ok, old} <- Names.parse(old),
         {:ok, new} <- Names.parse(new),
         renaming = Renaming.new(project, old, new),
         :ok <- Checks.run(renaming) do
      {:ok,
       @steps
       |> Enum.reduce(Draft.new(project), & &1.run(&2, renaming))
       |> Draft.to_changeset("Rename #{Names.format(old)} to #{Names.format(new)}")}
    end
  end
end
