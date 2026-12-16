defmodule ElixirRefactor.SyntaxTest do
  use ExUnit.Case, async: true

  alias ElixirRefactor.Syntax

  defp parse(code), do: Sourceror.parse_string!(code)

  test "range excludes comments" do
    assert "# c\nfoo(1)" |> parse() |> Syntax.range() == {{2, 1}, {2, 7}}

    for code <- ["alias A.B", "alias A.{B, C}", "f(1)", "x.y", "f do\n  1\nend", "@a 1"] do
      [alone, commented] =
        for text <- [code, code <> "  # c\nx"],
            do: text |> parse() |> Syntax.expressions() |> hd() |> Syntax.range()

      assert {code, commented} == {code, alone}
    end
  end

  test "option finds a value" do
    {_, _, [_, opts]} = parse("import A, only: 1")
    assert {:__block__, _, [1]} = Syntax.option(opts, :only)
    assert Syntax.option(opts, :except) == nil
  end

  test "split_head handles guards, missing parentheses and unnamed heads" do
    assert {:f, _, [_], {:is_atom, _, _}} =
             "f(x) when is_atom(x)" |> parse() |> Syntax.split_head()

    assert {:f, _, [], nil} = "f" |> parse() |> Syntax.split_head()
    assert {nil, _, [], nil} = Syntax.split_head(1)
  end

  test "expressions of a body" do
    assert Syntax.expressions(nil) == []
    assert [_, _] = "a\nb" |> parse() |> Syntax.expressions()
    assert [_] = "a()" |> parse() |> Syntax.expressions()
    assert [_] = ":a" |> parse() |> Syntax.expressions()
    assert Syntax.expressions({:__block__, [], []}) == []
  end
end
