defmodule ElixirRefactor.CLI.Main do
  @moduledoc "The entry point of the escript."

  alias ElixirRefactor.CLI

  @spec main([String.t()]) :: no_return()
  def main(argv) do
    argv
    |> CLI.run(%{terminal: CLI.TTY, files: CLI.Disk})
    |> System.halt()
  end
end
