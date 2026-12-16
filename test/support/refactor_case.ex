defmodule ElixirRefactor.RefactorCase do
  @moduledoc """
  Before/after assertions for refactorings.

  A project is a map of path to source. Files missing from `expected` must be unchanged, and a
  `nil` value means the file must be gone.
  """
  use ExUnit.CaseTemplate

  alias ElixirRefactor.Changeset
  alias ElixirRefactor.Project

  using do
    quote do
      import ElixirRefactor.RefactorCase
    end
  end

  def assert_refactored(before, refactoring, expected) do
    project = Project.new(before)
    assert project.invalid == %{}

    changeset =
      case refactoring.(project) do
        {:ok, changeset} -> changeset
        {:error, message} -> flunk("refactoring refused: #{message}")
      end

    actual = Changeset.apply(changeset, project.files)
    wanted = before |> Map.merge(expected) |> Map.reject(fn {_, text} -> text == nil end)

    assert Map.keys(actual) |> Enum.sort() == Map.keys(wanted) |> Enum.sort()
    for {path, text} <- wanted, do: assert({path, actual[path]} == {path, text})
    assert Project.new(actual).invalid == %{}

    changeset
  end

  def assert_refused(before, refactoring, pattern) do
    assert {:error, message} = refactoring.(Project.new(before))
    assert message =~ pattern
    message
  end
end
