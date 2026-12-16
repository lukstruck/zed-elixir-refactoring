defmodule ElixirRefactor.CLI.Commands.RenameModuleTest do
  use ExUnit.Case, async: true

  alias ElixirRefactor.CLI.Commands.RenameModule
  alias ElixirRefactor.FakeTerminal
  alias ElixirRefactor.Project

  defp run(options) do
    RenameModule.run(%{
      project: Project.new(%{"lib/a.ex" => "defmodule A do\nend\n"}),
      path: "lib/a.ex",
      line: 1,
      options: options,
      terminal: FakeTerminal
    })
  end

  test "asks for the new name, starting from the old one" do
    FakeTerminal.answer(ask: {:ok, "B"})
    assert {:ok, %{renames: %{"lib/a.ex" => "lib/b.ex"}}} = run([])
    assert_received {:ask, {"Rename A to", "A"}}
  end

  test "takes the new name from the options" do
    assert {:ok, %{title: "Rename A to C"}} = run(to: "C")
    refute_received {:ask, _}
  end
end
