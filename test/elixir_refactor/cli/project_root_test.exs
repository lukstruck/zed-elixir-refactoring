defmodule ElixirRefactor.CLI.ProjectRootTest do
  use ExUnit.Case, async: true

  alias ElixirRefactor.CLI.ProjectRoot

  defp find(path, existing), do: ProjectRoot.find(path, &(&1 in existing))

  test "is the closest directory with a mix.exs" do
    assert find("/a/b/lib/x/y.ex", ["/a/mix.exs", "/a/b/mix.exs"]) == {:ok, "/a/b"}
  end

  test "is the umbrella of an app" do
    assert find("/a/apps/b/lib/y.ex", ["/a/mix.exs", "/a/apps/b/mix.exs"]) == {:ok, "/a"}
    assert find("/a/apps/b/lib/y.ex", ["/a/apps/b/mix.exs"]) == {:ok, "/a/apps/b"}
  end

  test "is missing for files outside of projects" do
    assert find("/a/y.ex", []) == {:error, "There is no mix.exs above /a/y.ex"}
  end
end
