defmodule ElixirRefactor.RenameModule.Files do
  @moduledoc "Renames files that are named after a renamed module."
  @behaviour ElixirRefactor.RenameModule.Step

  alias ElixirRefactor.Draft
  alias ElixirRefactor.Names
  alias ElixirRefactor.RenameModule.Renaming

  @impl true
  def run(draft, %{project: project} = renaming) do
    for %{name: name, path: path} <- project.index.modules,
        Renaming.renames?(renaming, name),
        named_after?(path, name),
        new = Names.sibling_path(name, path, Renaming.rename(renaming, name)),
        new != path,
        reduce: draft do
      draft ->
        if is_map_key(project.files, new),
          do: Draft.warn(draft, "#{path} was not renamed, because #{new} already exists"),
          else: Draft.rename(draft, path, new)
    end
  end

  defp named_after?(path, name),
    do: Path.basename(path, Path.extname(path)) == Names.file_name([List.last(name)])
end
