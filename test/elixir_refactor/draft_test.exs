defmodule ElixirRefactor.DraftTest do
  use ExUnit.Case, async: true

  alias ElixirRefactor.Changeset
  alias ElixirRefactor.Draft
  alias ElixirRefactor.Edit
  alias ElixirRefactor.Project

  test "combines edits, directive changes and removed lines" do
    files = %{"a.ex" => "alias A\nalias B\n\nf()\ng()\n", "b.ex" => "x"}
    project = Project.new(files)
    [a, b] = project.index.directives

    changeset =
      project
      |> Draft.new()
      |> Draft.change(a, :drop)
      |> Draft.change(b, {:add, "alias C"})
      |> Draft.change(b, {:add, "alias D"})
      |> Draft.remove_lines("a.ex", [{4, 4}])
      |> Draft.edit("a.ex", Edit.new({{5, 1}, {5, 2}}, "h"))
      |> Draft.create("c.ex", "c")
      |> Draft.rename("b.ex", "d.ex")
      |> Draft.warn("a.ex", 1, "one")
      |> Draft.warn("two")
      |> Draft.to_changeset("Title")

    assert %Changeset{title: "Title", warnings: ["a.ex:1: one", "two"]} = changeset

    assert Changeset.apply(changeset, files) == %{
             "a.ex" => "alias B\nalias C\nalias D\n\nh()\n",
             "c.ex" => "c",
             "d.ex" => "x"
           }
  end

  test "remembers released references" do
    project = Project.new(%{"a.ex" => "A.f(A)"})
    [first, second] = project.index.module_refs
    draft = project |> Draft.new() |> Draft.release(first)
    assert Draft.released?(draft, first)
    refute Draft.released?(draft, second)
  end

  test "releases the names in dropped directives" do
    project = Project.new(%{"a.ex" => "alias A.{B, C}"})
    [b, _] = project.index.directives
    draft = project |> Draft.new() |> Draft.drop(b)
    released = for ref <- project.index.module_refs, Draft.released?(draft, ref), do: ref.module
    assert released == [[:A, :B]]
  end
end
