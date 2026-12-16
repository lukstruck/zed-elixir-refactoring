defmodule ElixirRefactor.HideFunction do
  @moduledoc "Makes a function private that only its own module uses."

  alias ElixirRefactor.Changeset
  alias ElixirRefactor.Draft
  alias ElixirRefactor.Edit
  alias ElixirRefactor.Function
  alias ElixirRefactor.HideFunction.Checks
  alias ElixirRefactor.HideFunction.Docs
  alias ElixirRefactor.Names
  alias ElixirRefactor.Project
  alias ElixirRefactor.Unseen

  @doc "Hides `function`, given as `name/arity`, of a module."
  @spec run(Project.t(), String.t(), String.t()) :: {:ok, Changeset.t()} | {:error, String.t()}
  def run(project, module, function) do
    with {:ok, function} <- Function.fetch(project, module, function),
         :ok <- Checks.run(project, function),
         {:ok, docs} <- Docs.edits(project, function) do
      {:ok,
       Draft.new(project)
       |> edit(docs ++ clauses(project, function))
       |> warn_unused(function)
       |> warn_unseen(function)
       |> Draft.to_changeset(
         "Make #{Names.format(function.module)}.#{Function.format(function)} private"
       )}
    end
  end

  defp edit(draft, edits),
    do: Enum.reduce(edits, draft, fn {path, edit}, draft -> Draft.edit(draft, path, edit) end)

  defp clauses(project, function) do
    for %{range: {{line, column}, _}} = clause <- project.index.definitions,
        clause.module == function.module,
        Function.covers?(function, clause.name, clause.arity),
        do: {clause.path, Edit.insert({line, column + String.length("def")}, "p")}
  end

  defp warn_unused(draft, function) do
    used? =
      Enum.any?(draft.project.index.calls, fn call ->
        Function.called_by?(function, call) and not within?(call.scope.function, function)
      end)

    if used?,
      do: draft,
      else: Draft.warn(draft, "Nothing uses #{Function.format(function)} once it is private")
  end

  defp within?({name, arity}, function), do: Function.covers?(function, name, arity)
  defp within?(nil, _function), do: false

  defp warn_unseen(draft, function) do
    for {path, line, message} <- Unseen.uses(draft.project, function), reduce: draft do
      draft -> Draft.warn(draft, path, line, message)
    end
  end
end
