defmodule ElixirRefactor.FakeFiles do
  @moduledoc "Serves files from memory and sends what would be written to the test."
  @behaviour ElixirRefactor.CLI.Files

  alias ElixirRefactor.Changeset

  def put(files), do: Process.put(__MODULE__, files)

  @impl true
  def read(path), do: {:ok, %{root: "/root", path: path, files: Process.get(__MODULE__)}}

  @impl true
  def write(root, changeset, files) do
    send(self(), {:write, root, Changeset.apply(changeset, files)})
    :ok
  end
end
