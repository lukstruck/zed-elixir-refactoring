defmodule ElixirRefactor.PlacementTest do
  use ExUnit.Case, async: true

  alias ElixirRefactor.Changeset
  alias ElixirRefactor.Draft
  alias ElixirRefactor.Placement
  alias ElixirRefactor.Project

  defp content(fields),
    do: Map.merge(%{directives: [], code: "", helpers: ""}, Map.new(fields))

  defp insert(text, fields) do
    project = Project.new(%{"a.ex" => text})
    [module | _] = project.index.modules

    project
    |> Draft.new()
    |> Placement.insert(module, content(fields))
    |> Draft.to_changeset("")
    |> Changeset.apply(project.files)
    |> Map.fetch!("a.ex")
  end

  test "builds a new module" do
    assert Placement.new_module([:A, :B], content(code: "  def f, do: 1")) ==
             "defmodule A.B do\n  def f, do: 1\nend\n"

    assert Placement.new_module([:A], content(directives: ["alias X", "alias Y"], code: "  f()")) ==
             "defmodule A do\n  alias X\n  alias Y\n\n  f()\nend\n"
  end

  test "fills an empty module" do
    assert insert("defmodule A do\n\t\nend", code: "  f()", directives: ["alias X"]) ==
             "defmodule A do\n  alias X\n\n  f()\nend"
  end

  test "puts functions after the public ones and helpers at the end" do
    assert insert(
             """
             defmodule A do
               def a, do: 1
               # b
               defp b, do: 1
             end
             """,
             code: "  new()",
             helpers: "  helper()"
           ) == """
           defmodule A do
             def a, do: 1

             new()

             # b
             defp b, do: 1

             helper()
           end
           """
  end

  test "puts functions before the private ones or after everything else" do
    assert insert("defmodule A do\n  use X\n\n  # b\n  defp b, do: 1\nend\n", code: "  new()") ==
             "defmodule A do\n  use X\n\n  new()\n\n  # b\n  defp b, do: 1\nend\n"

    assert insert("defmodule A do\n  use X\nend\n", code: "  new()", helpers: "  helper()") ==
             "defmodule A do\n  use X\n\n  new()\n\n  helper()\nend\n"
  end

  test "puts directives after the others, the docs, or at the start" do
    assert insert("defmodule A do\n  alias X\n  def a, do: 1\nend\n", directives: ["alias Y"]) ==
             "defmodule A do\n  alias X\n  alias Y\n  def a, do: 1\nend\n"

    assert insert("defmodule A do\n  @moduledoc false\nend\n",
             directives: ["alias Y"],
             code: "  f()"
           ) == "defmodule A do\n  @moduledoc false\n\n  alias Y\n\n  f()\nend\n"

    assert insert("defmodule A do\n  def a, do: 1\nend\n", directives: ["alias Y"]) ==
             "defmodule A do\n  alias Y\n\n  def a, do: 1\nend\n"
  end
end
