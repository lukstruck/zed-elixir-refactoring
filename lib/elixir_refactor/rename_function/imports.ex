defmodule ElixirRefactor.RenameFunction.Imports do
  @moduledoc "Renames the function in the lists of imports."
  @behaviour ElixirRefactor.RenameFunction.Step

  alias ElixirRefactor.Draft
  alias ElixirRefactor.Function

  @impl true
  def run(draft, %{function: function, project: %{index: index}} = renaming) do
    for directive <- index.directives,
        directive.kind == :import and directive.module == function.module,
        key <- [:only, :except],
        functions = Map.fetch!(directive, key),
        is_list(functions),
        renamed = Enum.map(functions, &rename(&1, renaming)),
        renamed != functions,
        reduce: draft,
        do: (draft -> Draft.change(draft, directive, {key, renamed}))
  end

  defp rename({name, arity} = signature, renaming) do
    if Function.covers?(renaming.function, name, arity),
      do: {String.to_atom(renaming.name), arity},
      else: signature
  end
end
