defmodule ElixirRefactor.RenameModule.ReferencesTest do
  use ExUnit.Case, async: true

  alias ElixirRefactor.Changeset
  alias ElixirRefactor.Project
  alias ElixirRefactor.RenameModule

  # Returns the code after the module `App.Old`, defined elsewhere, was renamed.
  defp rename(code, new) do
    project = Project.new(%{"a.ex" => code, "old.ex" => "defmodule App.Old do\nend"})
    {:ok, changeset} = RenameModule.run(project, "App.Old", new)
    Changeset.apply(changeset, project.files)["a.ex"]
  end

  test "renames full names, and modules below" do
    assert rename("[App.Old, %App.Old.Sub{}, App.Older, Old]", "App.New") ==
             "[App.New, %App.New.Sub{}, App.Older, Old]"

    assert rename("App.Old.f()", "New") == "New.f()"
  end

  test "renames aliases and their uses" do
    assert rename("alias App.Old\nOld.f(Old.Sub)", "App.New") == "alias App.New\nNew.f(New.Sub)"
    assert rename("alias App.Old\nOld.f()", "Lib.Old") == "alias Lib.Old\nOld.f()"
    assert rename("alias App.Old, as: O\nO.f()", "App.New") == "alias App.New, as: O\nO.f()"
    assert rename("alias App.Old.Sub\nSub.f()", "App.New") == "alias App.New.Sub\nSub.f()"
  end

  test "keeps the name of an alias if the new one is taken" do
    assert rename("alias App.Old\n[Old, New]", "App.New") == "alias App.New, as: Old\n[Old, New]"

    assert rename("alias B.New\nalias App.{Old, X}\n[Old, New]", "App.New") ==
             "alias B.New\nalias App.X\nalias App.New, as: Old\n[Old, New]"
  end

  test "renames through an alias of an outer module" do
    assert rename("alias Lib, as: App\nApp.Old", "App.New") == "alias Lib, as: App\nApp.Old"
    assert rename("alias App, as: A\nA.Old", "App.New") == "alias App, as: A\nA.New"
    assert rename("alias App, as: A\nA.Old", "Lib.New") == "alias App, as: A\nLib.New"
  end

  test "renames entries of a multi-alias" do
    assert rename("alias App.{Old, X}\nOld", "App.New") == "alias App.{New, X}\nNew"
    assert rename("alias App.{Old, X}\nOld", "Lib.New") == "alias App.X\nalias Lib.New\nNew"
    assert rename("alias App.Old.{A, B}\nA", "App.New") == "alias App.New.{A, B}\nA"
  end

  test "renames definitions, and leaves names that follow from them" do
    assert rename("defmodule App.Old.A do\n  [__MODULE__, __MODULE__.B, App.Old.A]\nend", "App.N") ==
             "defmodule App.N.A do\n  [__MODULE__, __MODULE__.B, App.N.A]\nend"

    assert rename("defmodule App do\n  __MODULE__.Old\nend", "App.New") ==
             "defmodule App do\n  __MODULE__.New\nend"
  end

  test "escapes aliases that would capture the new name" do
    assert rename("alias B.New\n[App.Old, New]", "New") == "alias B.New\n[Elixir.New, New]"
  end

  test "renames nested modules" do
    code =
      "defmodule App do\n  defmodule Old do\n    defmodule A do\n    end\n  end\n  Old.A\nend"

    project = Project.new(%{"a.ex" => code})
    {:ok, changeset} = RenameModule.run(project, "App.Old", "App.New")
    assert Changeset.apply(changeset, project.files)["a.ex"] == String.replace(code, "Old", "New")

    assert {:error, "App.Old is defined inside App" <> _} =
             RenameModule.run(project, "App.Old", "Lib.New")
  end

  test "refuses names that are missing or taken" do
    project = Project.new(%{"a.ex" => "defmodule A do\nend\ndefmodule B do\nend"})
    assert {:error, "There is no module C"} = RenameModule.run(project, "C", "D")
    assert {:error, "There already is a module B"} = RenameModule.run(project, "A", "B")
    assert {:error, "A already has that name"} = RenameModule.run(project, "A", "A")
    assert {:error, "\"b\" is not a module name"} = RenameModule.run(project, "A", "b")
  end
end
