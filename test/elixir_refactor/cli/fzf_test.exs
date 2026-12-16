defmodule ElixirRefactor.CLI.FzfTest do
  use ExUnit.Case, async: true

  alias ElixirRefactor.CLI.Fzf

  test "takes the selected item, or what was typed" do
    assert Fzf.answer("ap\nApp.B\n", 0) == {:ok, "App.B"}
    assert Fzf.answer("\nApp.B\n", 0) == {:ok, "App.B"}
    assert Fzf.answer(" App.New \n", 1) == {:ok, "App.New"}
  end

  test "is cancelled by Esc or an empty answer" do
    assert Fzf.answer("", 130) == :cancel
    assert Fzf.answer("\n", 1) == :cancel
  end

  test "explains failures" do
    assert {:error, "Please install fzf" <> _} = Fzf.answer("", 127)
    assert {:error, "fzf failed with status 2"} = Fzf.answer("", 2)
  end
end
