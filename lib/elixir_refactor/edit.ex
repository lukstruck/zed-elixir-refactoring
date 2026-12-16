defmodule ElixirRefactor.Edit do
  @moduledoc """
  A replacement of a source range with new text.

  Positions are `{line, column}`, both starting at 1, with an exclusive end. Columns count
  graphemes, as the Elixir tokenizer does.
  """

  @enforce_keys [:range, :text]
  defstruct [:range, :text]

  @type position :: {pos_integer(), pos_integer()}
  @type range :: {position(), position()}
  @type t :: %__MODULE__{range: range(), text: String.t()}

  @spec new(range(), String.t()) :: t()
  def new(range, text), do: %__MODULE__{range: range, text: text}

  @spec insert(position(), String.t()) :: t()
  def insert(position, text), do: new({position, position}, text)

  @doc """
  Applies edits to a text. Insertions at the same position keep their order.

  Raises if two edits overlap, since the result would depend on their order.
  """
  @spec apply_all(String.t(), [t()]) :: String.t()
  def apply_all(text, []), do: text

  def apply_all(text, edits) do
    lines = text |> String.split("\n") |> List.to_tuple()
    edits = edits |> Enum.uniq_by(&uniq_key/1) |> Enum.sort_by(&sort_key/1)

    {parts, last} =
      Enum.map_reduce(edits, {1, 1}, fn %{range: {from, to}} = edit, position ->
        if from < position do
          raise ArgumentError, "overlapping edit at #{inspect(from)}: #{inspect(edit.text)}"
        end

        {[slice(lines, position, from), edit.text], to}
      end)

    IO.iodata_to_binary([parts, slice(lines, last, {tuple_size(lines) + 1, 1})])
  end

  defp slice(_lines, position, position), do: ""

  defp slice(lines, {line, from}, {line, to}),
    do: lines |> line_text(line) |> String.slice((from - 1)..(to - 2)//1)

  defp slice(lines, {first, from}, {last, to}) do
    head = lines |> line_text(first) |> String.slice((from - 1)..-1//1)
    middle = for line <- (first + 1)..(last - 1)//1, do: line_text(lines, line)

    if last > tuple_size(lines) do
      Enum.join([head | middle], "\n")
    else
      tail = lines |> line_text(last) |> String.slice(0, to - 1)
      Enum.join([head | middle] ++ [tail], "\n")
    end
  end

  defp line_text(lines, line) when line <= tuple_size(lines), do: elem(lines, line - 1)
  defp line_text(_lines, _line), do: ""

  # The same rewrite may be requested twice, but two equal insertions are both wanted.
  defp uniq_key(%{range: {same, same}}), do: make_ref()
  defp uniq_key(edit), do: edit

  defp sort_key(%{range: {from, to}}), do: {from, to}
end
