defmodule ElixirRefactor.CLI.Commands.RenameModule do
  @moduledoc "Renames the module at the cursor."

  @behaviour ElixirRefactor.CLI.Command

  alias ElixirRefactor.Cursor
  alias ElixirRefactor.Names
  alias ElixirRefactor.RenameModule

  @impl true
  def name, do: "rename-module"

  @impl true
  def summary, do: "Rename a module or move it to another namespace, with its file and submodules"

  @impl true
  def switches, do: [to: :string]

  @impl true
  def run(%{project: project, options: options, terminal: terminal} = context) do
    with {:ok, module} <- Cursor.module_at(project, context.path, context.line),
         old = Names.format(module.name),
         {:ok, new} <- if(options[:to], do: {:ok, options[:to]}, else: ask(terminal, old)) do
      RenameModule.run(project, old, new)
    end
  end

  defp ask(terminal, old), do: terminal.ask("Rename #{old} to", old)
end
