defmodule ElixirRefactor.RenameModule.Checks do
  @moduledoc "Finds the reason why a module cannot be renamed."

  alias ElixirRefactor.Names
  alias ElixirRefactor.RenameModule.Renaming

  @spec run(Renaming.t()) :: :ok | {:error, String.t()}
  def run(renaming) do
    Enum.find_value([&same/1, &missing/1, &taken/1, &nested/1], :ok, fn check ->
      if reason = check.(renaming), do: {:error, reason}
    end)
  end

  defp same(%{old: name, new: name}), do: "#{Names.format(name)} already has that name"
  defp same(_renaming), do: nil

  defp missing(%{old: old} = renaming) do
    if old not in names(renaming), do: "There is no module #{Names.format(old)}"
  end

  defp taken(renaming) do
    names = names(renaming)

    Enum.find_value(names, fn name ->
      new = Renaming.rename(renaming, name)

      # A name that its module gives up is free.
      if new != name and new in names and not Renaming.renames?(renaming, new),
        do: "There already is a module #{Names.format(new)}"
    end)
  end

  defp nested(%{project: %{index: index}} = renaming) do
    Enum.find_value(index.module_refs, fn ref ->
      if ref.role == :definition and Renaming.renames?(renaming, ref.module) and
           Renaming.written(renaming, ref) == :error do
        {{line, _}, _} = ref.range

        "#{Names.format(ref.module)} is defined inside #{Names.format(ref.scope.module)}, so its " <>
          "name must stay below that (#{ref.scope.path}:#{line})"
      end
    end)
  end

  defp names(renaming), do: Enum.map(renaming.project.index.modules, & &1.name)
end
