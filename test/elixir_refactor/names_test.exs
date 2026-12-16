defmodule ElixirRefactor.NamesTest do
  use ExUnit.Case, async: true

  alias ElixirRefactor.Index.Scope
  alias ElixirRefactor.Names

  test "parses modules and functions" do
    assert Names.parse("My.App2") == {:ok, [:My, :App2]}
    for text <- ["", "my", "My.", "My app"], do: assert({:error, _} = Names.parse(text))
    assert Names.parse_function("ok?/2") == {:ok, {:ok?, 2}}
    assert {:error, _} = Names.parse_function("go")
  end

  test "uses aliases that are in scope" do
    scope = %Scope{aliases: %{B: {[:A, :B], nil}, D: {[:A, :B, :C], nil}}}
    assert Names.name_in(scope, [:A, :B]) == "B"
    assert Names.name_in(scope, [:A, :B, :C, :X]) == "D.X"
    assert Names.name_in(scope, [:A]) == "A"
    assert Names.name_in(scope, [:B, :X]) == "Elixir.B.X"
    assert Names.name_in(scope, :lists) == ":lists"
  end

  test "places a module next to another" do
    assert Names.sibling_path([:A, :B], "lib/a/b.ex", [:A, :CoolC, :D]) == "lib/a/cool_c/d.ex"
    assert Names.sibling_path([:A, :B], "lib/x.ex", [:A, :C]) == "lib/c.ex"
    assert Names.sibling_path([:B], "lib/ab.exs", [:C]) == "lib/c.exs"
  end
end
