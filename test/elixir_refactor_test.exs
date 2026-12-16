defmodule ElixirRefactorTest do
  use ExUnit.Case
  doctest ElixirRefactor

  test "greets the world" do
    assert ElixirRefactor.hello() == :world
  end
end
