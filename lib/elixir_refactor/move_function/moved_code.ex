defmodule ElixirRefactor.MoveFunction.MovedCode do
  @moduledoc "Takes the code out of the source module and puts it in the target."
  @behaviour ElixirRefactor.MoveFunction.Step

  alias ElixirRefactor.Draft
  alias ElixirRefactor.Excerpt
  alias ElixirRefactor.Lines
  alias ElixirRefactor.MoveFunction.MovedCode.Adaptation
  alias ElixirRefactor.MoveFunction.MovedCode.Calls
  alias ElixirRefactor.MoveFunction.MovedCode.Docs
  alias ElixirRefactor.MoveFunction.MovedCode.ModuleNames
  alias ElixirRefactor.MoveFunction.MovedCode.UnknownCalls
  alias ElixirRefactor.Placement
  alias ElixirRefactor.Surroundings

  # Names come first, as they decide which aliases the target gets.
  @adaptations [ModuleNames, Calls, UnknownCalls, Docs]

  @impl true
  def run(draft, move) do
    adaptation = Enum.reduce(@adaptations, Adaptation.new(draft, move), & &1.run(&2))
    {directives, changes} = Surroundings.directives(adaptation.surroundings)

    changes
    |> Enum.reduce(adaptation.draft, fn {directive, change}, draft ->
      Draft.change(draft, directive, change)
    end)
    |> Draft.remove_lines(move.source.path, move.ranges)
    |> place(move, %{
      directives: directives,
      code: excerpt(adaptation, move.ranges -- move.helper_ranges),
      helpers: excerpt(adaptation, move.helper_ranges)
    })
  end

  defp excerpt(%{move: move, edits: edits}, ranges),
    do: Excerpt.text(move.project, move.source.path, ranges, edits, indentation(move))

  defp indentation(%{target: nil}), do: "  "

  defp indentation(%{target: target, project: project}),
    do: project.files[target.path] |> Lines.split() |> Placement.indentation(target)

  defp place(draft, %{target: nil} = move, content),
    do: Draft.create(draft, move.target_path, Placement.new_module(move.target_name, content))

  defp place(draft, move, content), do: Placement.insert(draft, move.target, content)
end
