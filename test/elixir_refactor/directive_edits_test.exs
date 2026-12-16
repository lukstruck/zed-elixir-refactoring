defmodule ElixirRefactor.DirectiveEditsTest do
  use ExUnit.Case, async: true

  alias ElixirRefactor.DirectiveEdits
  alias ElixirRefactor.Edit
  alias ElixirRefactor.Lines
  alias ElixirRefactor.Project

  # Changes are given by the alias name of the directive.
  defp change(text, changes) do
    directives = Project.new(%{"a.ex" => text}).index.directives
    changes = for {as, change} <- changes, d <- directives, d.as == as, do: {d, change}
    {edits, removed} = DirectiveEdits.build(text, changes)
    Edit.apply_all(text, edits ++ Lines.remove(text, removed))
  end

  test "drops, adds and replaces" do
    assert change("alias A.B\nalias C\n", B: :drop) == "alias C\n"
    assert change("  alias A.B\nx\n", B: {:add, "alias D"}) == "  alias A.B\n  alias D\nx\n"
    assert change("alias A.B # b\n", B: {:add, "alias D"}, B: :drop) == "alias D # b\n"
  end

  test "changes the lists of imports" do
    assert change("import A, only: [f: 1, g: 2]", A: {:only, [g: 2]}) == "import A, only: [g: 2]"
    assert change("import A, except: [f: 1]", A: {:except, []}) == "import A"

    assert change("import A, only: [f: 1]\n", A: {:only, [g: 2]}, A: {:add, "import B"}) ==
             "import A, only: [g: 2]\nimport B\n"
  end

  test "changes entries of multi-aliases" do
    text = "alias A.{B, C, D}\n"
    assert change(text, C: :drop) == "alias A.{B, D}\n"
    assert change(text, C: :drop, B: :drop) == "alias A.D\n"
    assert change(text, B: :drop, C: :drop, D: :drop) == ""
    assert change(text, C: :drop, C: {:add, "alias A.X"}) == "alias A.{B, D, X}\n"
    assert change(text, C: :drop, C: {:add, "alias X.Y"}) == "alias A.{B, D}\nalias X.Y\n"
    assert change(text, C: {:add, "alias A.X"}) == "alias A.{B, C, D}\nalias A.X\n"
  end
end
