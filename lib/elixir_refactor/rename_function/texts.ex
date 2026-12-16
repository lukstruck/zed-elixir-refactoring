defmodule ElixirRefactor.RenameFunction.Texts do
  @moduledoc "Renames the function in documentation, and points out uses that are not certain."
  @behaviour ElixirRefactor.RenameFunction.Step

  alias ElixirRefactor.Draft
  alias ElixirRefactor.Function
  alias ElixirRefactor.Mentions
  alias ElixirRefactor.Unseen

  @impl true
  def run(draft, renaming), do: draft |> docs(renaming) |> warnings(renaming)

  defp docs(draft, %{project: project, function: function, name: name}) do
    all = Function.all(project.index, function.module)
    remote = Mentions.of_renamed_remote(function, all, name)
    local = Mentions.of_renamed_local(function, name)

    for %{kind: :doc, scope: scope} = text <- project.index.texts,
        replacements = if(scope.module == function.module, do: local ++ remote, else: remote),
        edit <- Mentions.edits(project, text, replacements),
        reduce: draft,
        do: (draft -> Draft.edit(draft, scope.path, edit))
  end

  defp warnings(draft, %{project: project, function: function}) do
    for {path, line, message} <- Unseen.uses(project, function), reduce: draft do
      draft -> Draft.warn(draft, path, line, message)
    end
  end
end
