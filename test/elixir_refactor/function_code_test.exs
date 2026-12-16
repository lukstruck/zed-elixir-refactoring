defmodule ElixirRefactor.FunctionCodeTest do
  use ExUnit.Case, async: true

  alias ElixirRefactor.Function
  alias ElixirRefactor.FunctionCode
  alias ElixirRefactor.Project

  defp locate(text, arity \\ 1) do
    facts = Project.new(%{"a.ex" => text}).index
    module = List.last(facts.modules)
    FunctionCode.locate(text, facts, module, Function.find(facts, module.name, :f, arity))
  end

  test "includes what describes the function" do
    assert locate("""
           defmodule A do
             # section

             # comment
             @doc "f"
             @spec f(integer()) :: 1
             @spec g() :: 1
             @impl true
             def f(0), do: 0

             # other clause
             def f(x) do
               x
             end
             @doc "g"
             def g, do: 1
           end
           """) == {:ok, [{4, 5}, {6, 6}, {8, 8}, {9, 9}, {11, 14}]}
  end

  test "finds specs away from the function" do
    assert locate("defmodule A do\n  @spec f(x) :: x when x: 1\n  @a 1\n  def f(x), do: x\nend") ==
             {:ok, [{2, 2}, {4, 4}]}
  end

  test "fails if other code is on the same line" do
    assert locate("defmodule A do\n  def f(x), do: x; def g, do: 1\nend") == {:error, 2}
    assert locate("defmodule A do def f(x), do: x end") == {:error, 1}
  end

  test "fails if a clause is inside another construct" do
    assert locate("defmodule A do\n  if true do\n    def f(x), do: x\n  end\nend") == {:error, 3}
  end
end
