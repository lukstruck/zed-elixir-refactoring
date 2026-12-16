defmodule ElixirRefactor.CLI.Arguments do
  @moduledoc "Understands the arguments of the command line."

  @common [yes: :boolean, help: :boolean]

  @type t :: %{command: module(), file: String.t(), line: pos_integer(), options: keyword()}

  @spec parse([String.t()], [module()]) :: {:ok, t()} | :help | {:error, String.t()}
  def parse(argv, commands) do
    command = Enum.find(commands, &(&1.name() == List.first(argv)))

    cond do
      argv == [] or "--help" in argv or "-h" in argv or hd(argv) == "help" -> :help
      command == nil -> {:error, "Unknown command #{hd(argv)}"}
      true -> parse_command(command, tl(argv))
    end
  end

  defp parse_command(command, argv) do
    switches = @common ++ command.switches()

    case OptionParser.parse(argv, strict: switches, aliases: [y: :yes]) do
      {options, [file, line], []} -> with_line(command, file, Integer.parse(line), options)
      {_, _, [{option, nil} | _]} -> {:error, "Unknown or incomplete option #{option}"}
      {_, _, [{option, value} | _]} -> {:error, "#{value} is no value for #{option}"}
      {_, _, []} -> {:error, "#{command.name()} needs a file and a line"}
    end
  end

  defp with_line(command, file, {line, ""}, options) when line > 0,
    do: {:ok, %{command: command, file: file, line: line, options: options}}

  defp with_line(_, _, _, _), do: {:error, "The line must be a positive number"}

  @spec usage([module()]) :: String.t()
  def usage(commands) do
    """
    Usage: elixir-refactor COMMAND FILE LINE [options]

    Refactors what is at the line of the file, after showing what would change.

    Commands:
    #{Enum.map_join(commands, "\n", &describe/1)}

    Options of all commands:
      -y, --yes   Change files without asking
      -h, --help  Show this text\
    """
  end

  defp describe(command) do
    options =
      Enum.map_join(command.switches(), fn {name, type} ->
        value = if type == :boolean, do: "", else: " VALUE"
        " [--#{name |> to_string() |> String.replace("_", "-")}#{value}]"
      end)

    "  #{command.name()}#{options}\n      #{command.summary()}"
  end
end
