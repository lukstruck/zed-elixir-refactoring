defmodule ElixirRefactor.FakeTerminal do
  @moduledoc "Gives prepared answers and sends all it is told to the test."
  @behaviour ElixirRefactor.CLI.Terminal

  def answer(answers), do: Process.put(__MODULE__, Map.new(answers))

  @impl true
  def pick(prompt, items), do: respond(:pick, {prompt, items}, :cancel)
  @impl true
  def ask(prompt, initial), do: respond(:ask, {prompt, initial}, :cancel)
  @impl true
  def confirm?(question), do: respond(:confirm?, question, false)
  @impl true
  def print(text), do: respond(:print, text, :ok)
  @impl true
  def print_error(text), do: respond(:print_error, text, :ok)
  @impl true
  def interactive?, do: respond(:interactive?, nil, true)
  @impl true
  def colours?, do: false

  defp respond(kind, message, default) do
    send(self(), {kind, message})
    Map.get(Process.get(__MODULE__, %{}), kind, default)
  end
end
