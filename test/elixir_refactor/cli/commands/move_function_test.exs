defmodule ElixirRefactor.CLI.Commands.MoveFunctionTest do
  use ExUnit.Case, async: true

  alias ElixirRefactor.CLI.Commands.MoveFunction
  alias ElixirRefactor.FakeTerminal
  alias ElixirRefactor.Project

  @files %{
    "a.ex" => """
    defmodule App.A.One do
      def plain, do: 1
      def helped, do: help()
      defp help, do: 1
      @x 1
      def stuck, do: @x
    end
    """,
    "b.ex" => "defmodule App.B do\nend\n",
    "c.ex" => "defmodule App.A.Two do\nend\n",
    "d.ex" => "defmodule AAA do\nend\n"
  }

  defp run(line, options \\ []) do
    MoveFunction.run(%{
      project: Project.new(@files),
      path: "a.ex",
      line: line,
      options: options,
      terminal: FakeTerminal
    })
  end

  test "offers other modules, the closest first" do
    FakeTerminal.answer(pick: {:ok, "App.B"})
    assert {:ok, %{edits: %{"b.ex" => _}}} = run(2)
    assert_received {:pick, {"Move plain/0 to", ["App.A.Two", "App.B", "AAA"]}}
  end

  test "passes on that the user cancelled" do
    assert run(2) == :cancel
  end

  test "asks whether private functions should move along" do
    FakeTerminal.answer(confirm?: true)
    assert {:ok, _} = run(3, to: "App.B")
    assert_received {:confirm?, question}
    assert question =~ "private function help/0"
  end

  test "refuses if private functions should stay" do
    assert {:error, message} = run(3, to: "App.B")
    assert message =~ "--with-private"
  end

  test "does not ask about private functions with the option" do
    assert {:ok, _} = run(3, to: "App.B", with_private: true)
    refute_received {:confirm?, _}
  end

  test "does not offer what would not help" do
    assert {:error, message} = run(6, to: "App.B")
    assert message =~ "@x"
    refute_received {:confirm?, _}
  end
end
