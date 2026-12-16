defmodule ElixirRefactor.CLI.Disk do
  @moduledoc "Reads and writes the files of a Mix project."

  @behaviour ElixirRefactor.CLI.Files

  alias ElixirRefactor.CLI.ProjectRoot
  alias ElixirRefactor.CLI.SourceFiles
  alias ElixirRefactor.CLI.WritePlan

  @impl true
  def read(path) do
    path = Path.expand(path)

    with true <- File.regular?(path) || {:error, "There is no file #{path}"},
         {:ok, root} <- ProjectRoot.find(path, &File.regular?/1) do
      files =
        for file <- list(root),
            {:ok, text} <- [File.read(file)],
            String.valid?(text),
            into: %{} do
          {Path.relative_to(file, root), text}
        end

      {:ok, %{root: root, path: Path.relative_to(path, root), files: files}}
    end
  end

  defp list(directory) do
    directory
    |> File.ls()
    |> case do
      {:ok, names} -> names
      {:error, _} -> []
    end
    |> Enum.flat_map(fn name ->
      path = Path.join(directory, name)

      case File.lstat(path) do
        {:ok, %{type: :directory}} -> if SourceFiles.enter?(name), do: list(path), else: []
        {:ok, %{type: :regular}} -> if SourceFiles.source?(name), do: [path], else: []
        _ -> []
      end
    end)
  end

  @impl true
  def write(root, changeset, files) do
    plan = WritePlan.new(changeset, files)

    case Enum.reject(plan.expected, fn {path, text} -> current(root, path) == text end) do
      [] ->
        carry_out(plan, root)

      changed ->
        paths = Enum.map_join(changed, ", ", &elem(&1, 0))
        {:error, "Nothing was changed, because these files changed in the meantime: #{paths}"}
    end
  end

  defp current(root, path) do
    case File.read(Path.join(root, path)) do
      {:ok, text} -> text
      {:error, :enoent} -> nil
      {:error, reason} -> {:error, reason}
    end
  end

  defp carry_out(plan, root) do
    for {from, to} <- plan.renames,
        do: File.rename!(Path.join(root, from), prepare(Path.join(root, to)))

    for {path, text} <- plan.writes, do: File.write!(prepare(Path.join(root, path)), text)
    for path <- plan.deletes, do: File.rm!(Path.join(root, path))
    :ok
  rescue
    error in [File.Error, File.RenameError] ->
      {:error, "Some files may already be changed: #{Exception.message(error)}"}
  end

  defp prepare(path) do
    path |> Path.dirname() |> File.mkdir_p!()
    path
  end
end
