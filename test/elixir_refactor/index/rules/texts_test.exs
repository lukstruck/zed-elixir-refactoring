defmodule ElixirRefactor.Index.Rules.TextsTest do
  use ElixirRefactor.IndexCase, async: true

  defp index(code), do: facts(code, [Rules.Texts, Rules.References])

  test "finds strings that span lines, except heredocs" do
    assert pick(index(~s("a\nb")).texts, [:kind, :range]) == [[:multiline, {{1, 1}, {2, 3}}]]
    assert [%{kind: :multiline}] = index(~s("a\#{1}\nb")).texts
    assert [%{kind: :multiline}] = index("~s(a\nb)").texts
    assert index(~s("""\na\n"""\n"a\\nb")).texts == []
    assert index("<<1,\n2>>").texts == []
  end

  test "finds templates" do
    assert [%{kind: :template}] = index(~s(~H"""\n<.a />\n""")).texts
  end

  test "looks into interpolations" do
    assert [%{module: [:A]}] = index(~S("a#{A}")).module_refs
    assert [%{module: [:A]}] = index(~S|~r(a#{A})|).module_refs
  end
end
