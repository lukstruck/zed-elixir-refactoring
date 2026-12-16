defmodule ElixirRefactor.RenameModule.TextsTest do
  use ExUnit.Case, async: true

  alias ElixirRefactor.Changeset
  alias ElixirRefactor.Project
  alias ElixirRefactor.RenameModule

  defp rename(files) do
    project = files |> Map.put("old.ex", "defmodule App.Old do\nend\n") |> Project.new()
    {:ok, changeset} = RenameModule.run(project, "App.Old", "App.New")
    {Changeset.apply(changeset, project.files), changeset.warnings}
  end

  test "renames modules in docs" do
    code = ~s(defmodule A do\n  @doc "See App.Old.f/1, not App.Older or X.App.Old"\nend)
    {files, _} = rename(%{"a.ex" => code})
    assert files["a.ex"] =~ "See App.New.f/1, not App.Older or X.App.Old"
  end

  test "renames modules in templates" do
    code = """
    defmodule A do
      alias App.Old
      def a(assigns), do: ~H"<Old.b x={%Old{}} y={App.Old.f()} /> Old"
    end
    """

    {files, _} = rename(%{"a.ex" => code, "a.heex" => "<App.Old.b />"})
    assert files["a.ex"] =~ ~S|<New.b x={%New{}} y={App.New.f()} /> Old"|
    assert files["a.heex"] == "<App.New.b />"
  end

  test "warns about files with syntax errors" do
    assert {_, ["a.ex:2: not renamed" <> _]} = rename(%{"a.ex" => "(\nApp.Old.f()"})
  end
end
