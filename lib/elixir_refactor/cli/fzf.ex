defmodule ElixirRefactor.CLI.Fzf do
  @moduledoc "Builds the arguments of fzf and understands its answers."

  @common ~w(--layout=reverse --height=100% --border --no-multi)

  @doc "For choosing an item, or using the typed text with Alt-Enter."
  @spec pick(String.t()) :: [String.t()]
  def pick(prompt) do
    @common ++
      ["--prompt=#{prompt}: ", "--print-query", "--bind=alt-enter:print-query"] ++
      [
        "--header=Enter: use the selected name, or the typed one if none matches. Alt-Enter: use the typed name"
      ]
  end

  @doc "For changing a text."
  @spec ask(String.t(), String.t()) :: [String.t()]
  def ask(prompt, initial) do
    @common ++
      ["--prompt=#{prompt}: ", "--query=#{initial}", "--disabled", "--bind=enter:print-query"] ++
      ["--header=Enter: continue. Esc: cancel"]
  end

  @doc "Understands the output and exit status."
  @spec answer(String.t(), non_neg_integer()) ::
          {:ok, String.t()} | :cancel | {:error, String.t()}
  def answer(_output, 130), do: :cancel
  def answer(_output, 127), do: {:error, "Please install fzf, or say what you want with --to"}

  # The query comes first, then the selected item if there is one.
  def answer(output, status) when status in [0, 1] do
    case output |> String.split("\n", trim: true) |> List.last("") |> String.trim() do
      "" -> :cancel
      text -> {:ok, text}
    end
  end

  def answer(_output, status), do: {:error, "fzf failed with status #{status}"}
end
