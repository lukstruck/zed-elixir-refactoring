defmodule ElixirRefactor.Index.Rules.DirectivesTest do
  use ElixirRefactor.IndexCase, async: true

  defp index(code), do: facts(code, [Rules.Directives, Rules.References])

  test "an alias gives meaning to the names after it" do
    facts = index("B\nalias A.B\nB.C")

    assert pick(facts.module_refs, [:module, :via, :role]) == [
             [[:B], nil, :plain],
             [[:A, :B], nil, {:directive, {"a.ex", 2, 1}}],
             [[:A, :B, :C], {"a.ex", 2, 1}, :plain]
           ]
  end

  test "an alias ends with its block" do
    assert [_, %{module: [:A, :B]}, %{module: [:B]}] =
             index("if x do\n  alias A.B\n  B\nend\nB").module_refs
  end

  test "reads :as, :only and :except" do
    facts = index("alias A, as: B\nimport C, only: [f: 1]\nimport D, except: [g: 2]\nimport E")

    assert pick(facts.directives, [:kind, :module, :as, :only, :except]) == [
             [:alias, [:A], :B, nil, nil],
             [:import, [:C], :C, [f: 1], nil],
             [:import, [:D], :D, nil, [g: 2]],
             [:import, [:E], :E, nil, nil]
           ]

    assert Enum.map(facts.module_refs, & &1.module) == [[:A], [:C], [:D], [:E]]
  end

  test "a multi-alias has one directive per entry" do
    facts = index("alias A.{B, C.D}\nD")
    assert pick(facts.directives, [:module, :as]) == [[[:A, :B], :B], [[:A, :C, :D], :D]]

    assert [[:A], [:A, :B], [:A, :C, :D], [:A, :C, :D]] =
             Enum.map(facts.module_refs, & &1.module)

    assert List.last(facts.module_refs).via == {"a.ex", 1, 13}
  end

  test "`use` may name a module dynamically" do
    assert index("use unquote(x), y: A").module_refs |> pick([:module]) == [[[:A]]]
  end
end
