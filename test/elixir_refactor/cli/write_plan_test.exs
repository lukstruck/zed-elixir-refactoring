defmodule ElixirRefactor.CLI.WritePlanTest do
  use ExUnit.Case, async: true

  alias ElixirRefactor.Changeset
  alias ElixirRefactor.CLI.WritePlan
  alias ElixirRefactor.Edit

  @files %{"a" => "a\n", "b" => "b\n", "c" => "c\n", "d" => "d\n"}

  test "writes only what changed, and renames first" do
    changeset = %Changeset{
      edits: %{"a" => [Edit.insert({1, 1}, "x")]},
      renames: %{"a" => "z", "b" => "y"},
      creates: %{"n" => "n\n"},
      deletes: ["c"]
    }

    assert WritePlan.new(changeset, @files) == %WritePlan{
             expected: %{
               "a" => "a\n",
               "z" => nil,
               "b" => "b\n",
               "y" => nil,
               "n" => nil,
               "c" => "c\n"
             },
             renames: %{"a" => "z", "b" => "y"},
             writes: %{"z" => "xa\n", "n" => "n\n"},
             deletes: ["c"]
           }
  end
end
