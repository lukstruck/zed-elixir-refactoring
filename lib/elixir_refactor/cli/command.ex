defmodule ElixirRefactor.CLI.Command do
  @moduledoc "A refactoring as it is offered on the command line."

  alias ElixirRefactor.Changeset
  alias ElixirRefactor.Project

  @type context :: %{
          project: Project.t(),
          path: String.t(),
          line: pos_integer(),
          options: keyword(),
          terminal: module()
        }

  @callback name() :: String.t()
  @callback summary() :: String.t()

  @doc "Switches for `OptionParser`, apart from the ones all commands have."
  @callback switches() :: keyword()

  @doc "Asks for what is missing in the options and runs the refactoring."
  @callback run(context()) :: {:ok, Changeset.t()} | {:error, String.t()} | :cancel
end
