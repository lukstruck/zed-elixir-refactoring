defmodule ElixirRefactor.Excerpt do
  @moduledoc "Takes lines out of a file, edited and indented for another place."

  alias ElixirRefactor.Edit
  alias ElixirRefactor.Lines
  alias ElixirRefactor.Project

  @doc """
  Returns the text of some lines, without a newline at the end.

  Ranges that do not touch are separated by a blank line.
  """
  @spec text(Project.t(), String.t(), [Lines.range()], [Edit.t()], String.t()) :: String.t()
  def text(project, path, ranges, edits, indentation) do
    lines = Lines.split(project.files[path])
    fixed = fixed_lines(project.index, path)

    ranges
    |> Enum.sort()
    |> Enum.map(fn {first, last} = range ->
      from = lines |> Lines.at(first) |> Lines.indentation()
      text = lines |> cut(range, edits) |> String.split("\n")

      {first, last,
       text |> Enum.with_index(&{first + &2, &1}) |> reindent(from, indentation, fixed)}
    end)
    |> Enum.reduce({nil, ""}, fn
      {_, last, text}, {nil, _} ->
        {last, text}

      {first, last, text}, {previous, all} when first == previous + 1 ->
        {last, all <> "\n" <> text}

      {_, last, text}, {_, all} ->
        {last, all <> "\n\n" <> text}
    end)
    |> elem(1)
  end

  # The lines of a string are part of its value, unless it is a heredoc.
  defp fixed_lines(index, path) do
    for %{kind: :multiline, range: {{first, _}, {last, _}}, scope: %{path: ^path}} <- index.texts,
        line <- (first + 1)..last//1,
        into: MapSet.new(),
        do: line
  end

  defp cut(lines, {first, last}, edits) do
    edits =
      for %{range: {{from, left}, {to, right}}} = edit <- edits, from in first..last do
        Edit.new({{from - first + 1, left}, {to - first + 1, right}}, edit.text)
      end

    first..last |> Enum.map_join("\n", &Lines.at(lines, &1)) |> Edit.apply_all(edits)
  end

  defp reindent(numbered, from, to, fixed),
    do: numbered |> Lines.reindent(from, to, fixed) |> Enum.join("\n")
end
