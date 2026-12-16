defmodule ElixirRefactor.RenameModule.FilesTest do
  use ExUnit.Case, async: true

  alias ElixirRefactor.Project
  alias ElixirRefactor.RenameModule

  defp renames(files, old, new) do
    {:ok, changeset} = files |> Project.new() |> RenameModule.run(old, new)
    {changeset.renames, changeset.warnings}
  end

  defp module(name), do: "defmodule #{name} do\nend\n"

  test "files follow their modules, modules below, and tests" do
    files = %{
      "lib/app/old.ex" => module("App.Old"),
      "lib/app/old/sub.ex" => module("App.Old.Sub"),
      "lib/other.ex" => module("App.Old.Other"),
      "lib/several.ex" => module("App.Old.More"),
      "test/app/old_test.exs" => module("App.OldTest")
    }

    assert renames(files, "App.Old", "Lib.BrandNew") ==
             {%{
                "lib/app/old.ex" => "lib/lib/brand_new.ex",
                "lib/app/old/sub.ex" => "lib/lib/brand_new/sub.ex",
                "test/app/old_test.exs" => "test/lib/brand_new_test.exs"
              }, []}
  end

  test "files in unconventional places stay in their directory" do
    files = %{"lib/web/controllers/old_controller.ex" => module("Web.OldController")}

    assert renames(files, "Web.OldController", "Web.NewController") ==
             {%{
                "lib/web/controllers/old_controller.ex" => "lib/web/controllers/new_controller.ex"
              }, []}
  end

  test "files are not overwritten" do
    files = %{"lib/old.ex" => module("Old"), "lib/new.ex" => ""}
    assert {renames, ["lib/old.ex was not renamed" <> _]} = renames(files, "Old", "New")
    assert renames == %{}
  end
end
