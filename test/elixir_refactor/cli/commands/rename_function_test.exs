defmodule ElixirRefactor.CLI.Commands.RenameFunctionTest do
  use ExUnit.Case, async: true

  alias ElixirRefactor.CLI.Commands.RenameFunction
  alias ElixirRefactor.FakeTerminal
  alias ElixirRefactor.Project

  defp run(options) do
    RenameFunction.run(%{
      project: Project.new(%{"lib/a.ex" => "defmodule A do\n  def a, do: 1\nend\n"}),
      path: "lib/a.ex",
      line: 2,
      options: options,
      terminal: FakeTerminal
    })
  end

  test "asks for the new name, starting from the old one" do
    FakeTerminal.answer(ask: {:ok, "b"})
    assert {:ok, %{title: "Rename A.a/0 to b"}} = run([])
    assert_received {:ask, {"Rename a/0 to", "a"}}
  end

  test "takes the new name from the options" do
    assert {:ok, %{title: "Rename A.a/0 to c"}} = run(to: "c")
    refute_received {:ask, _}
  end
end
