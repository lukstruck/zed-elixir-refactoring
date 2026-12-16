defmodule ElixirRefactor.ChangesetTest do
  use ExUnit.Case, async: true

  alias ElixirRefactor.Changeset
  alias ElixirRefactor.Edit

  test "applies edits, then renames, deletions and new files" do
    changeset = %Changeset{
      edits: %{"a" => [Edit.insert({1, 1}, "x")]},
      renames: %{"a" => "b"},
      deletes: ["c"],
      creates: %{"d" => "new"}
    }

    assert Changeset.apply(changeset, %{"a" => "a", "c" => "c", "e" => "e"}) ==
             %{"b" => "xa", "d" => "new", "e" => "e"}
  end

  test "knows when there is nothing to do" do
    assert Changeset.empty?(%Changeset{edits: %{"a" => []}})
    refute Changeset.empty?(%Changeset{deletes: ["a"]})
  end
end
