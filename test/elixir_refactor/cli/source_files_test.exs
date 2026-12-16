defmodule ElixirRefactor.CLI.SourceFilesTest do
  use ExUnit.Case, async: true

  alias ElixirRefactor.CLI.SourceFiles

  test "takes code and templates" do
    for name <- ~w(a.ex a.exs a.html.heex a.eex), do: assert(SourceFiles.source?(name))
    for name <- ~w(a.erl README.md ex .iex.exs), do: refute(SourceFiles.source?(name))
  end

  test "stays out of dependencies, build output and hidden directories" do
    for name <- ~w(lib test apps priv), do: assert(SourceFiles.enter?(name))
    for name <- ~w(deps _build node_modules .git .expert), do: refute(SourceFiles.enter?(name))
  end
end
