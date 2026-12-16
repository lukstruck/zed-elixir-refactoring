defmodule ElixirRefactor.EditTest do
  use ExUnit.Case, async: true

  alias ElixirRefactor.Edit

  test "replaces ranges in any order" do
    edits = [Edit.new({{2, 1}, {2, 4}}, "2"), Edit.new({{1, 5}, {1, 8}}, "one")]
    assert Edit.apply_all("abc def\ntwo\n", edits) == "abc one\n2\n"
  end

  test "deletes across lines" do
    assert Edit.apply_all("a\nb\nc\nd", [Edit.new({{2, 1}, {4, 1}}, "")]) == "a\nd"
    assert Edit.apply_all("a\nb", [Edit.new({{2, 1}, {3, 1}}, "")]) == "a\n"
  end

  test "keeps the order of insertions at one position, even equal ones" do
    edits = [Edit.insert({1, 2}, "1"), Edit.insert({1, 2}, "2"), Edit.insert({1, 2}, "1")]
    assert Edit.apply_all("ab", edits) == "a121b"
  end

  test "counts columns in graphemes" do
    assert Edit.apply_all("äö👩‍👩‍👧x", [Edit.new({{1, 4}, {1, 5}}, "y")]) == "äö👩‍👩‍👧y"
  end

  test "applies the same replacement only once" do
    edit = Edit.new({{1, 1}, {1, 2}}, "b")
    assert Edit.apply_all("a", [edit, edit]) == "b"
  end

  test "rejects overlapping edits" do
    edits = [Edit.new({{1, 1}, {1, 3}}, "x"), Edit.new({{1, 2}, {1, 4}}, "y")]
    assert_raise ArgumentError, ~r/overlapping/, fn -> Edit.apply_all("abcd", edits) end
  end
end
