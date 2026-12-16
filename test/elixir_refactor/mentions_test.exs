defmodule ElixirRefactor.MentionsTest do
  use ExUnit.Case, async: true

  alias ElixirRefactor.Edit
  alias ElixirRefactor.Function
  alias ElixirRefactor.Mentions
  alias ElixirRefactor.Project

  defp function(name, min_arity, arity),
    do: %Function{module: [:A, :B], name: name, min_arity: min_arity, arity: arity, kind: :def}

  defp replace(doc, replacements) do
    text = "@doc \"#{doc}\""
    project = Project.new(%{"a.ex" => text})
    [fact] = project.index.texts
    "@doc \"" <> new = Edit.apply_all(text, Mentions.edits(project, fact, replacements))
    String.trim_trailing(new, "\"")
  end

  test "renames remote functions" do
    go = function(:go, 1, 2)
    replacements = Mentions.of_remote([go], [go], [:C])
    assert replace("é A.B.go/1 A.B.go/2 A.B.go/3", replacements) == "é C.go/1 C.go/2 A.B.go/3"

    assert replace("A.B.go/10 X.A.B.go/1 A.B.gone(1)", replacements) ==
             "A.B.go/10 X.A.B.go/1 A.B.gone(1)"

    assert replace("iex> A.B.go(1)", replacements) == "iex> C.go(1)"
  end

  test "leaves calls alone if their arity matters" do
    go = function(:go, 1, 1)
    replacements = Mentions.of_remote([go], [go, function(:go, 2, 2)], [:C])
    assert replace("A.B.go(1) A.B.go/1", replacements) == "A.B.go(1) C.go/1"
  end

  test "qualifies local functions in backticks" do
    replacements = Mentions.of_local([function(:ok?, 1, 1)], [:C])
    assert replace("`ok?/1` ok?/1 `b.ok?/1`", replacements) == "`C.ok?/1` ok?/1 `b.ok?/1`"
  end
end
