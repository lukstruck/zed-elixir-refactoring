defmodule ElixirRefactor.TextEdits do
  @moduledoc "Replaces patterns in lines of text."

  alias ElixirRefactor.Edit
  alias ElixirRefactor.Lines

  @type replacement :: {Regex.t(), String.t()}

  @doc "Returns the edits that replace all matches in some lines."
  @spec build(String.t(), Lines.range(), [replacement()]) :: [Edit.t()]
  def build(text, {first, last}, replacements) do
    lines = Lines.split(text)

    for number <- first..last,
        line = Lines.at(lines, number),
        {pattern, replacement} <- replacements,
        [{start, length} | _] <- Regex.scan(pattern, line, return: :index) do
      range = {{number, column(line, start)}, {number, column(line, start + length)}}
      Edit.new(range, replacement)
    end
  end

  defp column(line, offset), do: (line |> binary_part(0, offset) |> String.length()) + 1
end
