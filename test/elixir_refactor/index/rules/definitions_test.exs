defmodule ElixirRefactor.Index.Rules.DefinitionsTest do
  use ElixirRefactor.IndexCase, async: true

  defp index(code), do: facts(code, [Rules.Definitions, Rules.References], module: [:A])

  test "finds clauses with their arities" do
    facts =
      index("""
      def f(a, b \\\\ 1) when a > b, do: a
      defp g, do: 1
      defmacro h(x) do
        x
      end
      """)

    assert pick(facts.definitions, [:kind, :name, :min_arity, :arity]) == [
             [:def, :f, 1, 2],
             [:defp, :g, 0, 0],
             [:defmacro, :h, 1, 1]
           ]

    assert hd(facts.definitions).name_range == {{1, 5}, {1, 6}}
  end

  test "references know the function they are in" do
    assert [%{scope: %{function: {:f, 1}}}] = index("def f(x), do: B").module_refs
  end

  test "finds delegates, under the name they call" do
    code = "defdelegate f(x), to: B\ndefdelegate g(x), to: B, as: :h\ndefdelegate i(), to: x()"

    assert pick(index(code).calls, [:form, :module, :name, :arity]) == [
             [:delegate, [:B], :f, 1],
             [:delegate, [:B], :h, 1]
           ]
  end

  test "ignores generated definitions" do
    assert index("def unquote(name)(x), do: x").definitions == []
    assert index("quote do\n  def f, do: 1\nend").definitions == []
  end
end
