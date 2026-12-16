defmodule ElixirRefactor.Index.ResolverTest do
  use ExUnit.Case, async: true

  alias ElixirRefactor.Index

  @library """
  defmodule Lib do
    def f(x, y \\\\ 1), do: x
    def g(x), do: x
    defp hidden, do: 1
  end
  """

  # Returns the module of every call to `name`.
  defp modules(code, name) do
    facts = Index.build([{"lib.ex", parse(@library)}, {"a.ex", parse(code)}])
    for %{name: ^name, scope: %{path: "a.ex"}} = call <- facts.calls, do: call.module
  end

  defp parse(code), do: Sourceror.parse_string!(code)

  test "finds functions of the same module, with default arguments" do
    code = "defmodule A do\n  def a(x, y \\\\ 1), do: a(x) + a(x, y) + a(1, 2, 3)\nend"
    assert modules(code, :a) == [[:A], [:A], nil]
  end

  test "finds imported functions" do
    assert modules("import Lib\nf(1)\nf(1, 2)", :f) == [[:Lib], [:Lib]]
    assert modules("import Lib\nhidden()", :hidden) == [nil]
    assert modules("import Lib, only: [f: 1]\nf(1)\nf(1, 2)", :f) == [[:Lib], nil]
    assert modules("import Lib, except: [f: 1]\nf(1)\nf(1, 2)", :f) == [nil, [:Lib]]
    assert modules("import Enum\nmap([], x)", :map) == [[:Enum]]
    assert modules("import Unknown\nf(1)", :f) == [nil]
  end

  test "prefers the module's own functions, except in quoted code" do
    own = "defmodule A do\n  import Lib, only: [g: 1]\n  def f(x), do: x\n"
    assert modules(own <> "  def a, do: f(1)\nend", :f) == [[:A]]
    assert modules(own <> "  def a, do: quote(do: f(1))\nend", :f) == [nil]
    assert modules(own <> "  def a, do: quote(do: g(1))\nend", :g) == [[:Lib]]
  end

  test "keeps types and functions apart" do
    code = "defmodule A do\n  @type t :: 1\n  @spec f(t) :: integer\n  def f(_), do: t()\nend"
    assert modules(code, :t) == [[:A], nil]
    assert modules(code, :integer) == [nil]
  end
end
