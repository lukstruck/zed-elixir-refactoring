defmodule ElixirRefactor.CLI.ArgumentsTest do
  use ExUnit.Case, async: true

  alias ElixirRefactor.CLI.Arguments
  alias ElixirRefactor.CLI.Commands.MoveFunction
  alias ElixirRefactor.CLI.Commands.RenameModule

  defp parse(line), do: line |> String.split() |> Arguments.parse([MoveFunction, RenameModule])

  test "reads command, place and options" do
    assert parse("move-function lib/a.ex 3 --to B --with-private -y") ==
             {:ok,
              %{
                command: MoveFunction,
                file: "lib/a.ex",
                line: 3,
                options: [to: "B", with_private: true, yes: true]
              }}
  end

  test "asks for help" do
    for line <- ["", "help", "--help", "move-function -h"], do: assert(parse(line) == :help)
  end

  test "explains mistakes" do
    for {line, message} <- [
          {"fly a 1", "Unknown command fly"},
          {"move-function a", "needs a file and a line"},
          {"move-function a b", "positive number"},
          {"move-function a 0", "positive number"},
          {"move-function a 1 --to", "option --to"},
          {"rename-module a 1 --with-private", "option --with-private"}
        ] do
      assert {:error, text} = parse(line)
      assert text =~ message
    end
  end

  test "describes the commands" do
    usage = Arguments.usage([MoveFunction])
    assert usage =~ "move-function [--to VALUE] [--with-private]\n      Move a public"
  end
end
