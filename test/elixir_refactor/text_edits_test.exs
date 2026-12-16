defmodule ElixirRefactor.TextEditsTest do
  use ExUnit.Case, async: true

  alias ElixirRefactor.Edit
  alias ElixirRefactor.TextEdits

  test "replaces matches in the given lines" do
    text = "a\né a b a\na"
    edits = TextEdits.build(text, {2, 2}, [{~r/a/, "x"}, {~r/b/, "yy"}])
    assert Edit.apply_all(text, edits) == "a\né x yy x\na"
  end
end
