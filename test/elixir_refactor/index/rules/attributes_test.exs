defmodule ElixirRefactor.Index.Rules.AttributesTest do
  use ElixirRefactor.IndexCase, async: true

  defp index(code), do: facts(code, [Rules.Attributes, Rules.Calls, Rules.References])

  test "tells reads from writes" do
    assert "@a 1\nf(@a)" |> index() |> Map.get(:attributes) |> pick([:name, :kind]) ==
             [[:a, :write], [:a, :read]]
  end

  test "finds types and specs" do
    code = "@type t(a) :: [a]\n@typep p :: 1\n@spec f(integer, x) :: t when x: var"

    assert code |> index() |> Map.get(:types) |> pick([:kind, :name, :arity]) ==
             [[:type, :t, 1], [:typep, :p, 0], [:spec, :f, 2]]
  end

  test "types refer to other types, with or without parentheses" do
    calls = index("@spec f(t, A.u()) :: t()").calls
    assert pick(calls, [:name, :arity]) == [[:t, 0], [:u, 0], [:t, 0]]
    assert Enum.all?(calls, & &1.scope.type)
    assert index("@type t(a) :: 1").calls == []
  end

  test "finds docs" do
    assert [%{kind: :doc, range: {{1, 6}, {1, 9}}}] = index(~s(@doc "x"\n@foo "y")).texts
    assert [%{module: [:A]}] = index(~S(@doc "#{A}")).module_refs
  end
end
