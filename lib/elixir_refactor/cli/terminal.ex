defmodule ElixirRefactor.CLI.Terminal do
  @moduledoc "What commands need to talk to the user."

  @type answer :: {:ok, String.t()} | :cancel | {:error, String.t()}

  @doc "Lets the user choose one of the items, or type something that is not among them."
  @callback pick(prompt :: String.t(), items :: [String.t()]) :: answer()

  @doc "Lets the user change a text."
  @callback ask(prompt :: String.t(), initial :: String.t()) :: answer()

  @doc "Asks a yes or no question. Without a terminal, the answer is no."
  @callback confirm?(question :: String.t()) :: boolean()

  @callback print(String.t()) :: :ok
  @callback print_error(String.t()) :: :ok
  @callback interactive?() :: boolean()
  @callback colours?() :: boolean()
end
