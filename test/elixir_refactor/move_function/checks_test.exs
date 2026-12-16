defmodule ElixirRefactor.MoveFunction.ChecksTest do
  use ElixirRefactor.RefactorCase, async: true

  alias ElixirRefactor.MoveFunction

  @source "defmodule Source do\n  def go(x), do: x\nend\n"
  @target "defmodule Target do\nend\n"

  defp refuse(source, target \\ @target, pattern) do
    assert_refused(
      %{"lib/source.ex" => source, "lib/target.ex" => target},
      &MoveFunction.run(&1, "Source", "go/1", "Target"),
      pattern
    )
  end

  test "refuses to leave private functions and module attributes behind" do
    source = """
    defmodule Source do
      @limit 3
      def go(x) when x < @limit, do: helper(x)
      defp helper(x), do: x
    end
    """

    message = refuse(source, "Cannot move go/1 from Source to Target:")
    assert message =~ "- it uses the private function helper/1 (lib/source.ex:3)"
    assert message =~ "- it uses the module attribute @limit (lib/source.ex:3)"
  end

  test "refuses to leave private types and macros behind" do
    refuse(
      """
      defmodule Source do
        @typep t :: atom()
        @spec go(t()) :: t()
        def go(x), do: x
      end
      """,
      "the private type t/0 (lib/source.ex:3)"
    )

    refuse(
      """
      defmodule Source do
        defmacro mac(x), do: x
        def go(x), do: mac(x)
      end
      """,
      "the macro mac/1 (lib/source.ex:3)"
    )
  end

  test "refuses callbacks, private functions and macros" do
    refuse("defmodule Source do\n  @impl true\n  def go(x), do: x\nend\n", "callback")
    refuse("defmodule Source do\n  def go(x), do: super(x)\nend\n", "uses super")
    refuse("defmodule Source do\n  defp go(x), do: x\nend\n", "it is private")
    refuse("defmodule Source do\n  defmacro go(x), do: x\nend\n", "it is a macro")
  end

  test "refuses operators" do
    assert_refused(
      %{"lib/source.ex" => "defmodule Source do\n  def a <~> b, do: a + b\nend\n"},
      &MoveFunction.run(&1, "Source", "<~>/2", "Target"),
      "not an ordinary one"
    )
  end

  test "refuses a target where the name is taken" do
    target = "defmodule Target do\n  def go(a, b \\\\ 1), do: a + b\nend\n"
    refuse(@source, target, "Target already defines go/2")

    target = "defmodule Target do\n  import Other, only: [go: 1]\nend\n"
    refuse(@source, target, "Target imports go/1 from Other")
  end

  test "refuses a target that functions cannot be added to" do
    refuse(@source, "defmodule Target, do: nil", "no do ... end block")
    refuse(@source, "defprotocol Target do\nend", "Target is a protocol")
    refuse(@source, "nil", "lib/target.ex already exists")

    assert_refused(
      %{"lib/source.ex" => @source},
      &MoveFunction.run(&1, "Source", "go/1", "Source"),
      "already in Source"
    )
  end

  test "refuses names that mean nothing" do
    files = %{"lib/source.ex" => @source, "lib/bad.ex" => "("}
    run = fn source, function -> &MoveFunction.run(&1, source, function, "Target") end

    assert_refused(files, run.("Nope", "go/1"), "no module Nope, but there are syntax errors")
    assert_refused(files, run.("Source", "go/2"), "no function go/2 in Source")
    assert_refused(files, run.("Source", "go"), "expected name/arity")
    assert_refused(files, run.("source", "go/1"), "not a module name")
  end

  test "refuses code that shares a line" do
    refuse("defmodule Source do\n  def a, do: 1; def go(x), do: x\nend\n", "lib/source.ex:2")
  end
end
