defmodule ElixirRefactor.MoveFunction do
  @moduledoc """
  Moves a public function to another module, and makes its callers follow.

  Each step contributes to a draft of the change and knows nothing about the others.
  """

  alias ElixirRefactor.Changeset
  alias ElixirRefactor.Draft
  alias ElixirRefactor.MoveFunction.Callers
  alias ElixirRefactor.MoveFunction.Checks
  alias ElixirRefactor.MoveFunction.Docs
  alias ElixirRefactor.MoveFunction.Helpers
  alias ElixirRefactor.MoveFunction.Imports
  alias ElixirRefactor.MoveFunction.Move
  alias ElixirRefactor.MoveFunction.MovedCode
  alias ElixirRefactor.MoveFunction.UnusedDirectives
  alias ElixirRefactor.MoveFunction.Warnings
  alias ElixirRefactor.Project

  # Each implements `ElixirRefactor.MoveFunction.Step`.
  @steps [MovedCode, Callers, Imports, Docs, UnusedDirectives, Warnings]

  @doc """
  Moves `function`, given as `name/arity`, from the module `source` to `target`.

  The target is created if it does not exist.

  With `with_private: true`, private functions that only the moved code uses move along.
  """
  @spec run(Project.t(), String.t(), String.t(), String.t(), keyword()) ::
          {:ok, Changeset.t()} | {:error, String.t()}
  def run(project, source, function, target, opts \\ []) do
    with {:ok, move} <- Move.new(project, source, function, target),
         {:ok, move} <- add_helpers(move, opts[:with_private]),
         :ok <- Checks.run(move) do
      {:ok,
       @steps
       |> Enum.reduce(Draft.new(project), & &1.run(&2, move))
       |> Draft.to_changeset(Move.title(move))}
    end
  end

  defp add_helpers(move, true), do: Helpers.add(move)
  defp add_helpers(move, _), do: {:ok, move}
end
