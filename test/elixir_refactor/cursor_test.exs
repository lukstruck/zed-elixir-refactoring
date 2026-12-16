defmodule ElixirRefactor.CursorTest do
  use ExUnit.Case, async: true

  alias ElixirRefactor.Cursor
  alias ElixirRefactor.Project

  @project Project.new(%{
             "a.ex" => """
             defmodule A do
               use GenServer

               @doc "x"
               @spec go(integer()) :: integer()
               def go(x) do
                 x
               end

               defp hidden, do: 1

               defmodule B do
                 def b, do: 1
               end
             end
             """,
             "b.ex" => "defmodule B do"
           })

  test "finds the function at a line" do
    for line <- 4..8 do
      assert {:ok, %{name: :go, arity: 1, kind: :def}} =
               Cursor.function_at(@project, "a.ex", line)
    end

    assert {:ok, %{name: :hidden, kind: :defp}} = Cursor.function_at(@project, "a.ex", 10)
    assert {:ok, %{name: :b, module: [:A, :B]}} = Cursor.function_at(@project, "a.ex", 13)
    assert {:error, message} = Cursor.function_at(@project, "a.ex", 2)
    assert message =~ "no function at a.ex:2"
  end

  test "finds the innermost module" do
    assert {:ok, %{name: [:A]}} = Cursor.module_at(@project, "a.ex", 2)
    assert {:ok, %{name: [:A, :B]}} = Cursor.module_at(@project, "a.ex", 12)
    assert {:error, message} = Cursor.module_at(@project, "b.ex", 1)
    assert message =~ "syntax error in line 1"
  end
end
