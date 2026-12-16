defmodule ElixirRefactor.Index.Rules.ModulesTest do
  use ElixirRefactor.IndexCase, async: true

  defp index(code), do: facts(code, [Rules.Modules, Rules.Directives, Rules.References])

  test "finds modules, protocols and implementations" do
    facts =
      index("""
      defmodule A do
        defmodule B.C do
        end

        defimpl P do
        end
      end

      defprotocol P do
      end

      defimpl P, for: A do
      end
      """)

    assert pick(facts.modules, [:kind, :name]) == [
             [:defmodule, [:A, :B, :C]],
             [:defimpl, [:P, :A]],
             [:defmodule, [:A]],
             [:defprotocol, [:P]],
             [:defimpl, [:P, :A]]
           ]
  end

  test "knows the body and the scope at its end" do
    assert [module] = index("defmodule A do\n  alias X.Y\n  :ok\nend").modules
    assert module.body == {{1, 13}, {4, 1}}
    assert %{module: [:A], aliases: %{Y: _}} = module.scope
    assert [_, _] = module.forms
    assert [%{body: nil}] = index("defmodule A, do: nil").modules
  end

  test "a nested module can be referred to by its short name" do
    assert [:definition, :definition, :plain] =
             index("defmodule A do\n  defmodule B do\n  end\n  B\nend").module_refs
             |> Enum.map(& &1.role)

    assert [_, _, %{module: [:A, :B]}] =
             index("defmodule A do\n  defmodule B do\n  end\n  B\nend").module_refs
  end

  test "ignores modules in quoted code" do
    assert index("quote do\n  defmodule A do\n  end\nend").modules == []
  end
end
