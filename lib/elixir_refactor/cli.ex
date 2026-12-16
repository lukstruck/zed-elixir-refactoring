defmodule ElixirRefactor.CLI do
  @moduledoc """
  The command line: runs a refactoring, shows what it would change and writes it if confirmed.

  Talking to the user and the file system is left to the modules in the environment.
  """

  alias ElixirRefactor.Changeset
  alias ElixirRefactor.CLI.Arguments
  alias ElixirRefactor.CLI.Commands
  alias ElixirRefactor.Diff
  alias ElixirRefactor.Project

  # Each implements `ElixirRefactor.CLI.Command`.
  @commands [
    Commands.MoveFunction,
    Commands.RenameFunction,
    Commands.HideFunction,
    Commands.RenameModule
  ]

  @type environment :: %{terminal: module(), files: module()}

  @doc "Returns the exit status."
  @spec run([String.t()], environment()) :: 0 | 1 | 2
  def run(argv, %{terminal: terminal} = environment) do
    case Arguments.parse(argv, @commands) do
      {:ok, arguments} ->
        arguments |> refactor(environment) |> report(terminal)

      :help ->
        terminal.print(Arguments.usage(@commands))
        0

      {:error, message} ->
        terminal.print_error(message <> "\n\n" <> Arguments.usage(@commands))
        2
    end
  end

  defp refactor(%{command: command, options: options} = arguments, environment) do
    %{terminal: terminal, files: files} = environment

    with {:ok, source} <- files.read(arguments.file),
         context = %{
           project: Project.new(source.files),
           path: source.path,
           line: arguments.line,
           options: options,
           terminal: terminal
         },
         {:ok, changeset} <- command.run(context),
         :ok <- confirm(changeset, source.files, options, terminal),
         :ok <- files.write(source.root, changeset, source.files) do
      {:ok, changeset.title}
    end
  end

  defp confirm(changeset, files, options, terminal) do
    if Changeset.empty?(changeset) do
      {:error, "There is nothing to change"}
    else
      show(changeset, files, terminal)

      cond do
        options[:yes] -> :ok
        not terminal.interactive?() -> {:error, "Nothing was changed. Use --yes to write files."}
        terminal.confirm?("#{changeset.title}?") -> :ok
        true -> :cancel
      end
    end
  end

  defp show(changeset, files, terminal) do
    changeset |> Diff.lines(files) |> Diff.format(terminal.colours?()) |> terminal.print()

    if changeset.warnings != [],
      do:
        terminal.print(
          "\nPlease check:\n" <> Enum.map_join(changeset.warnings, "\n", &"  - #{&1}")
        )
  end

  defp report({:ok, title}, terminal) do
    terminal.print("Done: #{title}")
    0
  end

  defp report(:cancel, terminal) do
    terminal.print("Nothing was changed.")
    0
  end

  defp report({:error, message}, terminal) do
    terminal.print_error(message)
    1
  end
end
