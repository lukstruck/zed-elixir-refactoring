defmodule ElixirRefactor.Index.Rules.ReferencesTest do
  use ElixirRefactor.IndexCase, async: true

  alias ElixirRefactor.Index.ModuleRef

  defp refs(code, scope \\ []), do: facts(code, [Rules.References], scope).module_refs

  test "finds module names anywhere in an expression" do
    assert "f(%A{}, [B.C | x], k: D)" |> refs() |> pick([:module]) == [[[:A]], [[:B, :C]], [[:D]]]
    assert [%{range: {{1, 3}, {1, 6}}}] = refs("f(A.B)")
  end

  test "finds __MODULE__" do
    assert [%{module: [:S]} = ref] = refs("%__MODULE__{}", module: [:S])
    assert ModuleRef.self?(ref)
    assert [%{module: [:S, :X]}] = refs("__MODULE__.X", module: [:S])
  end

  test "looks into names that are only known at runtime" do
    assert [%{module: [:B]}] = refs("f(B).C")
  end

  test "marks quoted code" do
    assert ["A" |> refs(), "quote do: A" |> refs()] |> Enum.map(&hd(&1).scope.quoted) ==
             [false, true]
  end

  test "does not count unquoted code as quoted" do
    assert "quote do: f(A, unquote(B))" |> refs() |> Enum.map(&{&1.module, &1.scope.quoted}) ==
             [{[:A], true}, {[:B], false}]
  end
end
