defmodule ElixirRefactor.CLI.Commands.HideFunctionTest do
  use ExUnit.Case, async: true

  alias ElixirRefactor.CLI.Commands.HideFunction
  alias ElixirRefactor.FakeTerminal
  alias ElixirRefactor.Project

  test "hides the function at the cursor" do
    context = %{
      project: Project.new(%{"lib/a.ex" => "defmodule A do\n  def a, do: 1\nend\n"}),
      path: "lib/a.ex",
      line: 2,
      options: [],
      terminal: FakeTerminal
    }

    assert {:ok, %{title: "Make A.a/0 private"}} = HideFunction.run(context)
  end
end
