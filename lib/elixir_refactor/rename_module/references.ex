defmodule ElixirRefactor.RenameModule.References do
  @moduledoc "Renames modules in code."
  @behaviour ElixirRefactor.RenameModule.Step

  alias ElixirRefactor.Draft
  alias ElixirRefactor.Edit
  alias ElixirRefactor.Names
  alias ElixirRefactor.RenameModule.Renaming

  @impl true
  def run(draft, %{project: %{index: index}} = renaming) do
    directives = Map.new(index.directives, &{&1.id, &1})

    for(
      ref <- index.module_refs,
      ref.written != [],
      Renaming.renames?(renaming, ref.module),
      do: ref
    )
    |> Enum.reduce(draft, &rename(&1, directives, renaming, &2))
    |> keep_names(renaming)
  end

  defp rename(%{role: {:entry, id}} = ref, directives, renaming, draft) do
    directive = directives[id]

    case {Renaming.written(renaming, ref), Renaming.keeps_name?(renaming, directive)} do
      {{:ok, name}, false} -> edit(draft, ref, name)
      {_, keeps_name?} -> split(draft, directive, keeps_name?, renaming)
    end
  end

  defp rename(ref, _directives, renaming, draft) do
    {:ok, name} = Renaming.written(renaming, ref)
    edit(draft, ref, name)
  end

  defp edit(draft, ref, name) do
    if name == old_name(ref),
      do: draft,
      else: Draft.edit(draft, ref.scope.path, Edit.new(ref.range, name))
  end

  # The entry no longer fits with the others.
  defp split(draft, directive, keeps_name?, renaming) do
    as = if keeps_name?, do: ", as: #{directive.as}"
    name = renaming |> Renaming.rename(directive.module) |> Names.format()

    draft
    |> Draft.change(directive, :drop)
    |> Draft.change(directive, {:add, "#{directive.kind} #{name}#{as}"})
  end

  defp old_name(%{written: [{:__MODULE__, _, _} | rest]}), do: Names.format(["__MODULE__" | rest])
  defp old_name(%{written: written}), do: Names.format(written)

  defp keep_names(draft, %{project: project} = renaming) do
    for directive <- project.index.directives,
        directive.entry == nil and Renaming.keeps_name?(renaming, directive),
        ref <- project.index.module_refs,
        ref.role == {:directive, directive.id},
        reduce: draft do
      draft ->
        insertion = Edit.insert(elem(ref.range, 1), ", as: #{directive.as}")
        Draft.edit(draft, ref.scope.path, insertion)
    end
  end
end
