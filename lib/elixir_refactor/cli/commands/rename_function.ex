defmodule ElixirRefactor.CLI.Commands.RenameFunction do
  @moduledoc "Renames the function at the cursor."

  @behaviour ElixirRefactor.CLI.Command

  alias ElixirRefactor.Cursor
  alias ElixirRefactor.Function
  alias ElixirRefactor.Names
  alias ElixirRefactor.RenameFunction

  @impl true
  def name, do: "rename-function"

  @impl true
  def summary, do: "Rename a function and everything that refers to it"

  @impl true
  def switches, do: [to: :string]

  @impl true
  def run(%{project: project, options: options, terminal: terminal} = context) do
    with {:ok, function} <- Cursor.function_at(project, context.path, context.line),
         old = Function.format(function),
         {:ok, new} <-
           if(options[:to],
             do: {:ok, options[:to]},
             else: terminal.ask("Rename #{old} to", to_string(function.name))
           ) do
      RenameFunction.run(project, Names.format(function.module), old, new)
    end
  end
end
