defmodule ElixirRefactor.ProjectTest do
  use ExUnit.Case, async: true

  alias ElixirRefactor.Project

  test "indexes Elixir files and keeps the others" do
    project = Project.new(%{"a.ex" => "defmodule A do\nend", "a.heex" => "<defmodule"})
    assert [%{name: [:A], path: "a.ex"}] = project.index.modules
    assert project.files["a.heex"] == "<defmodule"
    assert project.invalid == %{}
  end

  test "says why files could not be parsed" do
    project = Project.new(%{"a.ex" => "defmodule A do", "b.exs" => "\n)", "c.ex" => "C"})
    assert %{"a.ex" => "line 1: " <> _, "b.exs" => "line 2: " <> _} = project.invalid
    assert [%{module: [:C]}] = project.index.module_refs
  end
end
