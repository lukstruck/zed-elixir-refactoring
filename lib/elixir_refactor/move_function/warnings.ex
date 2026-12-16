defmodule ElixirRefactor.MoveFunction.Warnings do
  @moduledoc "Points out code that may have to be changed by hand."
  @behaviour ElixirRefactor.MoveFunction.Step

  alias ElixirRefactor.Draft
  alias ElixirRefactor.Function
  alias ElixirRefactor.MoveFunction.Move
  alias ElixirRefactor.Unseen

  @impl true
  def run(draft, move) do
    stays = Function.all(move.project.index, move.source.name) -- Move.functions(move)

    uses =
      for(function <- Move.functions(move), use <- uses(move, function), do: use) ++
        for(
          function <- stays,
          use <- uses(move, function),
          in_moved_template?(move, use),
          do: use
        )

    Enum.reduce(uses, draft, fn {path, line, message}, draft ->
      Draft.warn(draft, path, line, message)
    end)
  end

  defp uses(move, function), do: Unseen.uses(move.project, function)

  defp in_moved_template?(move, {path, line, _}) do
    Enum.any?(Move.moved(move, :texts), fn %{range: {{first, _}, {last, _}}} = text ->
      text.kind == :template and path == move.source.path and line in first..last
    end)
  end
end
