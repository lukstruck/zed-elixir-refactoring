defmodule ElixirRefactor.Diff do
  @moduledoc "Shows the difference between two versions of a set of files."

  alias ElixirRefactor.Changeset

  @context 3

  @type line :: {:header | :hunk | :eq | :del | :ins, String.t()}

  @doc "Returns the lines of a unified diff of what a changeset does."
  @spec lines(Changeset.t(), %{String.t() => String.t()}) :: [line()]
  def lines(changeset, files) do
    changed = Changeset.apply(changeset, files)
    sources = Map.new(changeset.renames, fn {from, to} -> {to, from} end)

    moved = for {to, from} <- sources, do: {from, to}
    gone = for path <- changeset.deletes, do: {path, nil}

    kept =
      for path <- Map.keys(changed), not is_map_key(sources, path) do
        {if(is_map_key(files, path), do: path), path}
      end

    (moved ++ gone ++ kept)
    |> Enum.sort_by(fn {from, to} -> to || from end)
    |> Enum.flat_map(fn {from, to} -> file({from, files[from]}, {to, changed[to]}) end)
  end

  defp file({path, text}, {path, text}), do: []

  defp file({from, before}, {to, changed}) do
    [{:header, "--- #{from || "/dev/null"}"}, {:header, "+++ #{to || "/dev/null"}"}] ++
      hunks(before || "", changed || "")
  end

  defp hunks(before, changed) do
    before
    |> split()
    |> List.myers_difference(split(changed))
    |> Enum.flat_map(fn {kind, lines} -> Enum.map(lines, &{kind, &1}) end)
    |> number()
    |> near_changes()
    |> Enum.chunk_while([], &chunk/2, &{:cont, Enum.reverse(&1), []})
    |> Enum.reject(&(&1 == []))
    |> Enum.flat_map(&hunk/1)
  end

  defp split(""), do: []
  defp split(text), do: text |> String.trim_trailing("\n") |> String.split("\n")

  # Adds the line numbers in both files.
  defp number(lines) do
    {numbered, _} =
      Enum.map_reduce(lines, {1, 1}, fn {kind, _} = line, {old, new} ->
        {{line, old, new},
         {if(kind == :ins, do: old, else: old + 1), if(kind == :del, do: new, else: new + 1)}}
      end)

    Enum.with_index(numbered)
  end

  defp near_changes(lines) do
    near =
      for {{{kind, _}, _, _}, index} <- lines,
          kind != :eq,
          i <- (index - @context)..(index + @context),
          into: MapSet.new(),
          do: i

    Enum.filter(lines, fn {_, index} -> index in near end)
  end

  defp chunk({_, index} = line, [{_, previous} | _] = chunk) when index > previous + 1,
    do: {:cont, Enum.reverse(chunk), [line]}

  defp chunk(line, chunk), do: {:cont, [line | chunk]}

  defp hunk([{{_, old, new}, _} | _] = lines) do
    count = fn other -> Enum.count(lines, fn {{{kind, _}, _, _}, _} -> kind != other end) end
    header = "@@ -#{start(old, count.(:ins))} +#{start(new, count.(:del))} @@"
    [{:hunk, header} | Enum.map(lines, fn {{line, _, _}, _} -> line end)]
  end

  defp start(_line, 0), do: "0,0"
  defp start(line, count), do: "#{line},#{count}"

  @doc "Formats a diff, with colours for a terminal if wanted."
  @spec format([line()], boolean()) :: String.t()
  def format(lines, colours?) do
    Enum.map_join(lines, "\n", fn {kind, text} ->
      {colour, prefix} = style(kind)

      [colour, prefix, text, :reset]
      |> IO.ANSI.format_fragment(colours?)
      |> IO.iodata_to_binary()
    end)
  end

  defp style(:header), do: {:bright, ""}
  defp style(:hunk), do: {:cyan, ""}
  defp style(:eq), do: {:normal, " "}
  defp style(:del), do: {:red, "-"}
  defp style(:ins), do: {:green, "+"}
end
