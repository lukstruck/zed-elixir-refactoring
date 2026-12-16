defmodule ElixirRefactor.CLI.Commands.HideFunction do
  @moduledoc "Makes the function at the cursor private."

  @behaviour ElixirRefactor.CLI.Command

  alias ElixirRefactor.Cursor
  alias ElixirRefactor.Function
  alias ElixirRefactor.HideFunction
  alias ElixirRefactor.Names

  @impl true
  def name, do: "hide-function"

  @impl true
  def summary, do: "Make a function private"

  @impl true
  def switches, do: []

  @impl true
  def run(%{project: project} = context) do
    with {:ok, function} <- Cursor.function_at(project, context.path, context.line),
         do: HideFunction.run(project, Names.format(function.module), Function.format(function))
  end
end
