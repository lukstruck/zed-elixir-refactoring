defmodule ElixirRefactor.MoveFunction.MovedCode.Docs do
  @moduledoc "Updates the documentation that moves along."
  @behaviour ElixirRefactor.MoveFunction.MovedCode.Adaptation

  alias ElixirRefactor.Function
  alias ElixirRefactor.Mentions
  alias ElixirRefactor.MoveFunction.Move
  alias ElixirRefactor.MoveFunction.MovedCode.Adaptation

  @impl true
  def run(%{move: %{source: %{name: source}} = move} = adaptation) do
    all = Function.all(move.project.index, source)
    moved = Move.functions(move)

    replacements =
      Mentions.of_remote(moved, all, move.target_name) ++ Mentions.of_local(all -- moved, source)

    edits =
      for %{kind: :doc} = text <- Move.moved(move, :texts),
          edit <- Mentions.edits(move.project, text, replacements),
          do: edit

    Adaptation.edit(adaptation, edits)
  end
end
