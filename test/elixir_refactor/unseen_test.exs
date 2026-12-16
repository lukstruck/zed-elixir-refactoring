defmodule ElixirRefactor.UnseenTest do
  use ExUnit.Case, async: true

  alias ElixirRefactor.Function
  alias ElixirRefactor.Project
  alias ElixirRefactor.Unseen

  @go %Function{module: [:App, :Source], name: :go, min_arity: 1, arity: 1, kind: :def}

  defp uses(files), do: files |> Project.new() |> Unseen.uses(@go)

  test "finds calls to modules that are only known at runtime" do
    code =
      "defmodule A do\n  def a(m), do: apply(m, :go, [1])\n  def b(m), do: m.go(1, 2)\n  def c(m), do: m.go(1)\nend"

    assert [{"a.ex", 2, "go/1 may be called" <> _}, {"a.ex", 4, _}] = uses(%{"a.ex" => code})
  end

  test "finds templates" do
    template = "<.go />\n<%= Source.go 1 %>\n<%= go(1) %>\n<.gone /> go x.go(1)"
    assert [{"a.heex", 1, _}, {"a.heex", 2, _}, {"a.heex", 3, _}] = uses(%{"a.heex" => template})

    code = "defmodule A do\n  def a(assigns), do: ~H\"<.go />\"\nend"
    assert [{"a.ex", 2, "the template may use go/1" <> _}] = uses(%{"a.ex" => code})
  end

  test "finds files with syntax errors" do
    assert [{"a.ex", 2, "syntax error" <> _}] = uses(%{"a.ex" => "(\nSource.go(1)"})
    assert uses(%{"a.ex" => "(\nOther.went(1)", "README.md" => "Source.go(1)"}) == []
  end
end
