defmodule ElixirRefactor.LinesTest do
  use ExUnit.Case, async: true

  alias ElixirRefactor.Edit
  alias ElixirRefactor.Lines

  defp remove(text, ranges), do: Edit.apply_all(text, Lines.remove(text, ranges))

  describe "remove" do
    test "keeps one gap between the neighbours" do
      assert remove("a\n\nb\n\nc\n", [{3, 3}]) == "a\n\nc\n"
      assert remove("a\nb\n\nc\n", [{2, 2}]) == "a\n\nc\n"
      assert remove("a\n\nb\nc\n", [{3, 3}]) == "a\n\nc\n"
    end

    test "leaves no gap at the start or end of a block" do
      assert remove("x do\n  a\n\n  b\nend\n", [{2, 2}]) == "x do\n  b\nend\n"
      assert remove("x do\n  a\n\n  b\nend\n", [{4, 4}]) == "x do\n  a\nend\n"
      assert remove("x do\n\n  b\n\nend\n", [{3, 3}]) == "x do\nend\n"
    end

    test "treats neighbouring ranges as one" do
      assert remove("x do\n  a\n  b\n\n  c\nend", [{3, 3}, {2, 2}]) == "x do\n  c\nend"
      assert remove("a\n\nb\n\nc\n\nd", [{3, 3}, {5, 5}]) == "a\n\nd"
    end
  end

  test "reindent leaves blank and fixed lines alone" do
    lines = [{1, "\ta"}, {2, ""}, {3, "\t\tb"}, {4, "\tc"}]

    assert Lines.reindent(lines, "\t", "    ", MapSet.new([4])) ==
             ["    a", "", "    \tb", "\tc"]
  end
end
