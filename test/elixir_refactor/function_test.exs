defmodule ElixirRefactor.FunctionTest do
  use ExUnit.Case, async: true

  alias ElixirRefactor.Function
  alias ElixirRefactor.Project

  @facts Project.new(%{
           "a.ex" => """
           defmodule A do
             def f(x, y \\\\ 1)
             def f(x, y), do: f(x) + y
             def f(x, y, z), do: x + y + z
             defp g, do: f(1, 2, 3)
             defmacro h, do: 1
           end
           """
         }).index

  test "find returns the function with its default arguments" do
    assert %Function{min_arity: 1, arity: 2, kind: :def} = Function.find(@facts, [:A], :f, 1)
    assert Function.find(@facts, [:A], :f, 2) == Function.find(@facts, [:A], :f, 1)
    assert %Function{min_arity: 3, arity: 3} = Function.find(@facts, [:A], :f, 3)
    assert Function.find(@facts, [:A], :f, 4) == nil
  end

  test "all lists each function once" do
    functions = Function.all(@facts, [:A])
    assert Enum.map(functions, &Function.format/1) == ["f/2", "f/3", "g/0", "h/0"]
    assert Enum.map(functions, &Function.private?/1) == [false, false, true, false]
    assert Enum.map(functions, &Function.macro?/1) == [false, false, false, true]
  end

  test "called_by? considers name, arity and module" do
    function = Function.find(@facts, [:A], :f, 1)
    assert Function.signatures(function) == [f: 1, f: 2]
    assert [%{arity: 1}] = Enum.filter(@facts.calls, &Function.called_by?(function, &1))
  end
end
