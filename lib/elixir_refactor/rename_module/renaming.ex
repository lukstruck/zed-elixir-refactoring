defmodule ElixirRefactor.RenameModule.Renaming do
  @moduledoc """
  Which modules get which names.

  Modules below a renamed one follow it, and so does its test. `aliases` maps the ids of `alias`
  directives to the names they will give, where those change.
  """

  alias ElixirRefactor.Index.Directive
  alias ElixirRefactor.Index.ModuleRef
  alias ElixirRefactor.Names
  alias ElixirRefactor.Project

  @enforce_keys [:project, :old, :new, :pairs]
  defstruct [:project, :old, :new, :pairs, aliases: %{}]

  @type t :: %__MODULE__{}

  @spec new(Project.t(), [atom()], [atom()]) :: t()
  def new(project, old, new) do
    tests = {append(old, "Test"), append(new, "Test")}
    test? = Enum.any?(project.index.modules, &(&1.name == elem(tests, 0)))
    pairs = if test?, do: [{old, new}, tests], else: [{old, new}]
    renaming = %__MODULE__{project: project, old: old, new: new, pairs: pairs}

    aliases =
      for %{kind: :alias, explicit_as: false} = directive <- project.index.directives,
          name = renaming |> rename(directive.module) |> last(),
          name != directive.as and not taken?(renaming, directive, name),
          into: %{},
          do: {directive.id, name}

    %{renaming | aliases: aliases}
  end

  defp append(module, suffix), do: List.update_at(module, -1, &:"#{&1}#{suffix}")

  defp last(module) when is_list(module), do: List.last(module)
  defp last(module), do: module

  @doc "Returns the name that a module will have."
  @spec rename(t(), term()) :: term()
  def rename(renaming, module) when is_list(module) do
    Enum.find_value(renaming.pairs, module, fn {old, new} ->
      if List.starts_with?(module, old), do: new ++ Enum.drop(module, length(old))
    end)
  end

  def rename(_renaming, module), do: module

  @spec renames?(t(), term()) :: boolean()
  def renames?(renaming, module), do: rename(renaming, module) != module

  @doc "Whether an alias has to keep its name, because the new one means something else."
  @spec keeps_name?(t(), Directive.t()) :: boolean()
  def keeps_name?(renaming, directive) do
    directive.kind == :alias and not directive.explicit_as and
      not is_map_key(renaming.aliases, directive.id) and
      last(rename(renaming, directive.module)) != directive.as
  end

  defp taken?(%{project: %{index: index}} = renaming, %{scope: %{path: path}} = directive, name) do
    module = rename(renaming, directive.module)

    Enum.any?(
      index.directives,
      &(&1.scope.path == path and &1.kind == :alias and &1.as == name and
          rename(renaming, &1.module) != module)
    ) or
      Enum.any?(
        index.module_refs,
        &(&1.scope.path == path and &1.via == nil and &1.role not in [:definition] and
            not match?({:entry, _}, &1.role) and match?([^name | _], &1.written))
      )
  end

  @doc """
  Returns how to write a reference after the renaming.

  Fails if the code around it decides the first part of the name, and that does not fit.
  """
  @spec written(t(), ModuleRef.t()) :: {:ok, String.t()} | :error
  def written(renaming, ref) do
    module = rename(renaming, ref.module)
    aliases = aliases(renaming, ref.scope)

    case base(renaming, ref) do
      nil ->
        captured? = is_map_key(aliases, hd(module))
        {:ok, if(captured?, do: "Elixir.", else: "") <> Names.format(module)}

      {base, name} ->
        base = rename(renaming, base)

        cond do
          List.starts_with?(module, base) and (name != [] or module != base) ->
            {:ok, Names.format(name ++ Enum.drop(module, length(base)))}

          name == [] ->
            :error

          true ->
            {:ok, Names.name_in(%{ref.scope | aliases: aliases}, module)}
        end
    end
  end

  # The module that the first part of a name stands for, and how that part is written. It is left
  # out where the surrounding module or directive gives it.
  defp base(renaming, %{scope: scope, written: [head | _] = written} = ref) do
    case {head, ref.role} do
      {{:__MODULE__, _, _}, _} -> {scope.module, ["__MODULE__"]}
      {:"Elixir", _} -> nil
      {_, {:entry, _}} -> {Enum.drop(ref.module, -length(written)), []}
      {_, :definition} when is_list(scope.module) -> {scope.module, []}
      _ -> aliased(renaming, scope.aliases[head], head)
    end
  end

  defp aliased(_renaming, nil, _as), do: nil
  defp aliased(renaming, {module, _} = entry, as), do: {module, [alias_name(renaming, as, entry)]}

  defp aliases(renaming, scope) do
    Map.new(scope.aliases, fn {as, {module, id} = entry} ->
      {alias_name(renaming, as, entry), {rename(renaming, module), id}}
    end)
  end

  # A nested module has an alias without a directive.
  defp alias_name(renaming, _as, {module, nil}), do: renaming |> rename(module) |> last()
  defp alias_name(renaming, as, {_module, id}), do: Map.get(renaming.aliases, id, as)
end
