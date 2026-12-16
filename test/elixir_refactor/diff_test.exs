defmodule ElixirRefactor.DiffTest do
  use ExUnit.Case, async: true

  alias ElixirRefactor.Changeset
  alias ElixirRefactor.Diff
  alias ElixirRefactor.Edit

  defp diff(changeset, files), do: changeset |> Diff.lines(files) |> Diff.format(false)

  test "shows changes with some context" do
    text = Enum.map_join(1..20, &"#{&1}\n")
    edits = [Edit.new({{5, 1}, {5, 2}}, "five"), Edit.insert({20, 1}, "new\n")]

    assert diff(%Changeset{edits: %{"a" => edits}}, %{"a" => text, "b" => "b"}) == """
           --- a
           +++ a
           @@ -2,7 +2,7 @@
            2
            3
            4
           -5
           +five
            6
            7
            8
           @@ -17,4 +17,5 @@
            17
            18
            19
           +new
            20\
           """
  end

  test "shows new, renamed and deleted files" do
    changeset = %Changeset{creates: %{"new" => "x\n"}, renames: %{"a" => "b"}, deletes: ["c"]}

    assert diff(changeset, %{"a" => "a\n", "c" => "c\n"}) == """
           --- a
           +++ b
           --- c
           +++ /dev/null
           @@ -1,1 +0,0 @@
           -c
           --- /dev/null
           +++ new
           @@ -0,0 +1,1 @@
           +x\
           """
  end

  test "colours lines" do
    assert Diff.format([{:ins, "a"}], true) == "\e[32m+a\e[0m"
  end
end
