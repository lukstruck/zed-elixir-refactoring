defmodule ElixirRefactor.CLI.WritePlan do
  @moduledoc "The steps that bring a changeset to the disk, and what they rely on."

  alias ElixirRefactor.Changeset

  defstruct expected: %{}, renames: %{}, writes: %{}, deletes: []

  @type t :: %__MODULE__{
          expected: %{String.t() => String.t() | nil},
          renames: %{String.t() => String.t()},
          writes: %{String.t() => String.t()},
          deletes: [String.t()]
        }

  @doc """
  Plans renames, then writes and deletions.

  `expected` has the text of every file that is touched, or `nil` if it must not exist.
  """
  @spec new(Changeset.t(), %{String.t() => String.t()}) :: t()
  def new(%{renames: renames} = changeset, files) do
    renamed = Map.new(files, fn {path, text} -> {Map.get(renames, path, path), text} end)

    writes =
      changeset
      |> Changeset.apply(files)
      |> Map.reject(fn {path, text} -> renamed[path] == text end)

    origins = Map.new(renames, fn {from, to} -> {to, from} end)
    written = for path <- Map.keys(writes), do: Map.get(origins, path, path)
    touched = written ++ Map.keys(renames) ++ Map.values(renames) ++ changeset.deletes

    %__MODULE__{
      expected: Map.new(touched, &{&1, files[&1]}),
      renames: renames,
      writes: writes,
      deletes: changeset.deletes
    }
  end
end
