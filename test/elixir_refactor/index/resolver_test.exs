defmodule ElixirRefactor.Index.ResolverTest do
  use ExUnit.Case, async: true

  alias ElixirRefactor.Index
  alias ElixirRefactor.Index.Call
  alias ElixirRefactor.Index.Resolver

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

  test "knows which names are available everywhere" do
    assert Resolver.built_in?(:length, 1)
    assert Resolver.built_in?(:for, 3)
    refute Resolver.built_in?(:length, 2)
  end

  test "knows the functions of the project and of Elixir" do
    facts = Index.build([{"lib.ex", parse(@library)}])
    assert Resolver.known?(facts, [:Lib])
    assert Resolver.known?(facts, [:Integer])
    refute Resolver.known?(facts, [:Ecto, :Query])
  end

  test "knows what may be a macro" do
    facts =
      Index.build([{"a.ex", parse("defmodule A do\n  defmacro m, do: 1\n  def f, do: 1\nend")}])

    maybe? = &Resolver.maybe_macro?(facts, %Call{module: &1, name: &2, arity: &3})

    assert maybe?.([:A], :m, 0)
    refute maybe?.([:A], :f, 0)
    assert maybe?.([:Integer], :is_odd, 1)
    refute maybe?.([:Integer], :digits, 1)
    assert maybe?.([:Ecto, :Query], :from, 2)
    refute maybe?.(:lists, :map, 2)
  end
end
