defmodule ElixirRefactor.Lines do
  @moduledoc "Works on whole lines, which keeps comments and formatting as they are."

  alias ElixirRefactor.Edit

  @type range :: {first :: pos_integer(), last :: pos_integer()}

  @spec split(String.t()) :: tuple()
  def split(text), do: text |> String.split("\n") |> List.to_tuple()

  @doc "Returns a line, or an empty string past the end."
  @spec at(tuple(), integer()) :: String.t()
  def at(lines, line) when line in 1..tuple_size(lines)//1, do: elem(lines, line - 1)
  def at(_lines, _line), do: ""

  @doc "Returns the numbers of the lines that match a pattern."
  @spec matching(String.t(), Regex.t()) :: [pos_integer()]
  def matching(text, pattern),
    do: for({line, n} <- text |> String.split("\n") |> Enum.with_index(1), line =~ pattern, do: n)

  @spec blank?(String.t()) :: boolean()
  def blank?(line), do: String.trim(line) == ""

  @spec indentation(String.t()) :: String.t()
  def indentation(line), do: hd(Regex.run(~r/^[ \t]*/, line))

  @doc "Joins ranges that touch, or that only blank lines separate."
  @spec merge([range()], tuple()) :: [range()]
  def merge(ranges, lines) do
    ranges
    |> Enum.sort()
    |> Enum.reduce([], fn
      {first, last}, [{previous_first, previous_last} | rest] = merged ->
        if Enum.all?((previous_last + 1)..(first - 1)//1, &blank?(at(lines, &1))),
          do: [{previous_first, max(previous_last, last)} | rest],
          else: [{first, last} | merged]

      range, [] ->
        [range]
    end)
    |> Enum.reverse()
  end

  @doc "Removes lines, along with blank lines that would be left over."
  @spec remove(String.t(), [range()]) :: [Edit.t()]
  def remove(text, ranges) do
    lines = split(text)

    for {first, last} <- merge(ranges, lines) do
      before = at(lines, first - 1)
      {first, last} = tidy(lines, first, last, blank?(before) or opens_block?(before))
      Edit.new({{first, 1}, {last + 1, 1}}, "")
    end
  end

  defp tidy(lines, first, last, _after_gap? = true) do
    next = skip_blank(lines, last + 1, 1)

    cond do
      closes_block?(at(lines, next)) -> {skip_blank(lines, first - 1, -1) + 1, next - 1}
      next > tuple_size(lines) -> {first, last}
      true -> {first, next - 1}
    end
  end

  defp tidy(_lines, first, last, _after_gap?), do: {first, last}

  defp skip_blank(lines, line, step) do
    if line in 1..tuple_size(lines)//1 and blank?(at(lines, line)),
      do: skip_blank(lines, line + step, step),
      else: line
  end

  defp opens_block?(line), do: line =~ ~r/(\bdo|->)\s*(#.*)?$/
  defp closes_block?(line), do: line =~ ~r/^\s*end\b/

  @doc """
  Changes the indentation of lines, given with their number.

  Blank lines and the `fixed` ones are left alone.
  """
  @spec reindent([{pos_integer(), String.t()}], String.t(), String.t(), MapSet.t()) :: [
          String.t()
        ]
  def reindent(numbered, from, to, fixed) do
    for {number, line} <- numbered do
      if number in fixed or blank?(line) or not String.starts_with?(line, from),
        do: line,
        else: to <> String.replace_prefix(line, from, "")
    end
  end
end
