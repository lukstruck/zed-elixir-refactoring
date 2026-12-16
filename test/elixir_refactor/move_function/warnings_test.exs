defmodule ElixirRefactor.MoveFunction.WarningsTest do
  use ExUnit.Case, async: true

  alias ElixirRefactor.MoveFunction
  alias ElixirRefactor.Project

  defp warnings(files) do
    {:ok, changeset} = files |> Project.new() |> MoveFunction.run("Source", "go/1", "Target")
    changeset.warnings
  end

  @source "defmodule Source do\n  def go(x), do: x\nend\n"

  test "points out code that may call the function" do
    caller = "defmodule Caller do\n  def a(mod), do: apply(mod, :go, [1])\nend\n"

    assert ["lib/caller.ex:2: go/1 may be called" <> _] =
             warnings(%{"lib/source.ex" => @source, "lib/caller.ex" => caller})

    assert warnings(%{"lib/source.ex" => @source}) == []
  end

  test "points out moved templates that use what stays" do
    source = """
    defmodule Source do
      def go(assigns), do: ~H"<.icon />"
      def icon(assigns), do: ~H"<.other />"
      def other(assigns), do: ~H""
    end
    """

    assert ["lib/source.ex:2: the template may use icon/1"] =
             warnings(%{"lib/source.ex" => source}) |> Enum.reject(&(&1 =~ "sigil_H"))
  end
end
