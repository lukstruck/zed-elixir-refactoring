defmodule ElixirRefactor.DirectiveEdits do
  @moduledoc """
  Turns changes of directives into edits.

  A change is one of

    * `:drop` - the directive is no longer needed
    * `{:add, text}` - another directive is needed, which replaces a dropped one
    * `{:only, functions}` and `{:except, functions}` - the new list of an import
  """

  alias ElixirRefactor.Edit
  alias ElixirRefactor.Index.Directive
  alias ElixirRefactor.Lines
  alias ElixirRefactor.Names
  alias ElixirRefactor.Syntax

  @type change :: :drop | {:add, String.t()} | {:only, list()} | {:except, list()}

  @doc "Returns edits, and lines to remove, for changes to directives of a file."
  @spec build(String.t(), [{Directive.t(), change()}]) :: {[Edit.t()], [Lines.range()]}
  def build(text, changes) do
    lines = Lines.split(text)

    # The entries of a multi-alias share a range, and change together.
    changes
    |> Enum.group_by(fn {directive, _} -> directive.range end)
    |> Enum.map(fn {_, [{directive, _} | _] = changes} ->
      build_one(directive, changes, lines)
    end)
    |> Enum.reduce({[], []}, fn {edits, removed}, {all_edits, all_removed} ->
      {edits ++ all_edits, removed ++ all_removed}
    end)
  end

  defp build_one(%{entry: nil} = directive, changes, lines) do
    changes = changes |> Enum.map(&elem(&1, 1)) |> Enum.uniq()
    added = for {:add, text} <- changes, do: text

    if :drop in changes,
      do: replace(directive, added, lines),
      else:
        {Enum.flat_map(changes, &list_edit(directive, &1)) ++ append(directive, added, lines), []}
  end

  defp build_one(
         %{node: {kind, _, [{{:., _, [prefix, _]}, _, entries} | _]}} = directive,
         changes,
         lines
       ) do
    dropped = for {%{entry: entry}, :drop} <- changes, do: entry
    prefix = Macro.to_string(prefix)
    added = Enum.uniq(for {_, {:add, text}} <- changes, do: text)

    {joining, added} =
      Enum.split_with(
        added,
        &(&1 =~ ~r/^#{kind} #{Regex.escape(prefix)}\.\w+$/ and dropped != [])
      )

    kept = for entry <- entries, entry not in dropped, do: Macro.to_string(entry)
    names = kept ++ Enum.map(joining, &String.replace_prefix(&1, "#{kind} #{prefix}.", ""))

    case {dropped, names} do
      {[], _} -> {append(directive, added, lines), []}
      {_, []} -> replace(directive, added, lines)
      {_, [name]} -> replace(directive, ["#{kind} #{prefix}.#{name}" | added], lines)
      _ -> replace(directive, ["#{kind} #{prefix}.{#{Enum.join(names, ", ")}}" | added], lines)
    end
  end

  defp replace(%{range: {{first, _}, {last, _}}}, [], _lines), do: {[], [{first, last}]}

  defp replace(directive, texts, lines),
    do: {[Edit.new(directive.range, Enum.join(texts, "\n" <> indentation(directive, lines)))], []}

  defp append(_directive, [], _lines), do: []

  defp append(%{range: {_, {last, _}}} = directive, texts, lines) do
    indentation = indentation(directive, lines)
    [Edit.insert({last + 1, 1}, Enum.map_join(texts, &"#{indentation}#{&1}\n"))]
  end

  defp indentation(%{range: {{first, _}, _}}, lines),
    do: lines |> Lines.at(first) |> Lines.indentation()

  defp list_edit(%{node: {_, _, [target, opts]}} = directive, {key, functions})
       when key in [:only, :except] do
    {_, {line, column}} = Syntax.range(target)
    {_, finish} = directive.range

    case {Syntax.option(opts, key), functions, opts} do
      {_, [], [_]} -> [Edit.new({{line, column}, finish}, "")]
      {list, _, _} -> [Edit.new(Syntax.range(list), format(functions))]
    end
  end

  defp list_edit(_directive, _change), do: []

  @doc "Formats functions as in `import M, only: [f: 1]`."
  def format(functions), do: inspect(functions, limit: :infinity, width: :infinity)

  @doc "Returns the text of an import of some functions."
  def import_text(name, functions), do: "import #{name}, only: #{format(functions)}"

  @doc "Returns the text of a directive with the module's full name."
  def text(%{kind: kind, module: module} = directive) do
    as = if directive.explicit_as, do: ", as: #{directive.as}"
    except = if directive.except not in [nil, []], do: ", except: #{format(directive.except)}"
    "#{kind} #{Names.format(module)}#{as}#{except}"
  end
end
