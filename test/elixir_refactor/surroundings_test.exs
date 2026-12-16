defmodule ElixirRefactor.SurroundingsTest do
  use ExUnit.Case, async: true

  alias ElixirRefactor.Project
  alias ElixirRefactor.Surroundings

  # Moves what `From` refers to into the surroundings of `To`.
  defp setup_modules(from, to) do
    facts = Project.new(%{"a.ex" => "defmodule From do\n#{from}\nend\n#{to}"}).index
    definition = Enum.find(facts.modules, &(&1.name == [:To]))
    directives = Enum.filter(facts.directives, &(&1.scope.module == [:From]))

    refs =
      for ref <- facts.module_refs, ref.role == :plain, ref.scope.module == [:From], do: ref

    {Surroundings.new(facts, [:To], definition), directives, refs}
  end

  defp name(from, to) do
    {surroundings, directives, [ref]} = setup_modules(from, to)
    {name, surroundings} = Surroundings.name(surroundings, ref, List.first(directives))
    {name, surroundings |> Surroundings.directives() |> elem(0)}
  end

  test "keeps names that mean the same" do
    assert name("A.B", "") == {"A.B", []}
    assert name("alias A.B\nB", "defmodule To do\nalias A.B\nend") == {"B", []}
  end

  test "brings aliases along unless their name is taken" do
    assert name("alias A.B\nB.C", "") == {"B.C", ["alias A.B"]}
    assert name("alias A.B, as: X\nX", "") == {"X", ["alias A.B, as: X"]}
    assert name("alias A.B\nB", "defmodule To do\nalias X.B\nend") == {"A.B", []}
    assert name("alias A.B\nB", "defmodule To do\nB\nend") == {"A.B", []}
    assert name("alias A.B\nB", "defmodule To do\nalias A.B, as: X\nend") == {"X", []}
  end

  test "writes names without an alias in full" do
    assert name("__MODULE__", "") == {"From", []}
    assert name("To", "") == {"__MODULE__", []}
    assert name("A", "defmodule To do\nalias X.A\nend") == {"Elixir.A", []}
  end

  @lib "defmodule Lib do\ndef f(x), do: x\ndef g, do: 1\nend\n"

  defp bring(to, functions) do
    {surroundings, [directive], []} = setup_modules("import Lib", @lib <> to)

    Enum.reduce_while(functions, surroundings, fn function, surroundings ->
      case Surroundings.import(surroundings, directive, function) do
        {:ok, surroundings} -> {:cont, surroundings}
        :error -> {:halt, :error}
      end
    end)
  end

  test "imports what is used" do
    surroundings = bring("", g: 0, f: 1, g: 0)
    assert Surroundings.directives(surroundings) == {["import Lib, only: [f: 1, g: 0]"], []}
  end

  test "extends existing imports" do
    surroundings = bring("defmodule To do\nimport Lib, only: [f: 1]\nend", f: 1, g: 0)

    assert {[], [{%{module: [:Lib]}, {:only, [f: 1, g: 0]}}]} =
             Surroundings.directives(surroundings)

    surroundings = bring("defmodule To do\nimport Lib, except: [f: 1]\nend", f: 1)
    assert {[], [{_, {:except, []}}]} = Surroundings.directives(surroundings)
  end

  test "does not import names that mean something else" do
    assert bring("defmodule To do\ndef f(x), do: x\nend", f: 1) == :error
    assert bring("defmodule To do\nimport X, only: [f: 1]\nend", f: 1) == :error
  end

  test "knows requires" do
    {surroundings, _, _} = setup_modules("", "defmodule To do\nrequire A\nimport B\nend")
    assert Surroundings.requires?(surroundings, [:A])
    assert Surroundings.requires?(surroundings, [:B])
    refute Surroundings.requires?(surroundings, [:C])
  end
end
