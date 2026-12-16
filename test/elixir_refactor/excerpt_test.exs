defmodule ElixirRefactor.ExcerptTest do
  use ExUnit.Case, async: true

  alias ElixirRefactor.Edit
  alias ElixirRefactor.Excerpt
  alias ElixirRefactor.Project

  defp excerpt(text, ranges, edits \\ [], indentation \\ ""),
    do: %{"a.ex" => text} |> Project.new() |> Excerpt.text("a.ex", ranges, edits, indentation)

  test "joins ranges" do
    assert excerpt("a\nb\nc\nd\n", [{4, 4}, {1, 1}, {2, 2}]) == "a\nb\n\nd"
  end

  test "edits before indenting" do
    edits = [Edit.new({{1, 1}, {1, 2}}, "x"), Edit.new({{2, 3}, {2, 4}}, "long")]
    assert excerpt("a\n  b\n", [{2, 2}], edits, "\t") == "\tlong"
  end

  test "indents heredocs, but keeps multi-line strings" do
    text = ~s(  f do\n    "a\n    b" <> """\n    c\n    """\n  end)
    expected = ~s(f do\n  "a\n    b" <> """\n  c\n  """\nend)
    assert excerpt(text, [{1, 6}]) == expected
  end
end
