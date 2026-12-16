defmodule ElixirRefactor.CLI.Files do
  @moduledoc "How the command line reads and writes a project."

  alias ElixirRefactor.Changeset

  @type files :: %{String.t() => String.t()}

  @doc "Reads the project around a file. Paths are relative to its root."
  @callback read(path :: String.t()) ::
              {:ok, %{root: String.t(), path: String.t(), files: files()}} | {:error, String.t()}

  @doc "Writes a change, unless the files it changes are not as they were read."
  @callback write(root :: String.t(), Changeset.t(), files()) :: :ok | {:error, String.t()}
end
