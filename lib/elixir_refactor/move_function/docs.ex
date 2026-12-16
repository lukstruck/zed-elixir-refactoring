defmodule ElixirRefactor.MoveFunction.Docs do
  @moduledoc "Updates the documentation of the code that stays."
  @behaviour ElixirRefactor.MoveFunction.Step

  alias ElixirRefactor.Draft
  alias ElixirRefactor.Function
  alias ElixirRefactor.Mentions
  alias ElixirRefactor.MoveFunction.Move

  @impl true
  def run(draft, %{source: %{name: source}, target_name: target} = move) do
    functions = Move.functions(move)
    remote = Mentions.of_remote(functions, Function.all(move.project.index, source), target)
    local = Mentions.of_local(functions, target)

    for %{kind: :doc, scope: scope} = text <- Move.remaining(move, :texts),
        replacements = if(scope.module == source, do: local ++ remote, else: remote),
        edit <- Mentions.edits(move.project, text, replacements),
        reduce: draft,
        do: (draft -> Draft.edit(draft, scope.path, edit))
  end
end
