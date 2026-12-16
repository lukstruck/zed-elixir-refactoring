defmodule ElixirRefactor.RenameModule.Texts do
  @moduledoc "Renames modules in documentation and templates, and warns about files it cannot read."
  @behaviour ElixirRefactor.RenameModule.Step

  alias ElixirRefactor.Draft
  alias ElixirRefactor.Lines
  alias ElixirRefactor.Names
  alias ElixirRefactor.Templates
  alias ElixirRefactor.TextEdits

  @impl true
  def run(draft, renaming),
    do: draft |> docs(renaming) |> templates(renaming) |> invalid(renaming)

  defp docs(draft, %{project: project} = renaming) do
    for %{kind: :doc, scope: %{path: path}, range: {{first, _}, {last, _}}} <- project.index.texts,
        edit <- TextEdits.build(project.files[path], {first, last}, full_names(renaming)),
        reduce: draft,
        do: (draft -> Draft.edit(draft, path, edit))
  end

  defp templates(draft, %{project: project} = renaming) do
    for path <- project.files |> Map.keys() |> Enum.sort(),
        range <- Templates.ranges(project, path),
        replacements = full_names(renaming) ++ aliases(renaming, path),
        edit <- TextEdits.build(project.files[path], range, replacements),
        reduce: draft,
        do: (draft -> Draft.edit(draft, path, edit))
  end

  defp invalid(draft, %{project: project} = renaming) do
    for path <- project.invalid |> Map.keys() |> Enum.sort(),
        {pattern, _} <- full_names(renaming),
        line <- Lines.matching(project.files[path], pattern),
        reduce: draft,
        do: (draft ->
               Draft.warn(draft, path, line, "not renamed, as the file has a syntax error"))
  end

  defp full_names(renaming),
    do: for({old, new} <- renaming.pairs, do: {pattern(Names.format(old)), Names.format(new)})

  # `Old.f` or `%Old{`, where an alias in the file changes.
  defp aliases(%{project: project} = renaming, path) do
    for directive <- project.index.directives,
        directive.scope.path == path,
        name = renaming.aliases[directive.id],
        uniq: true,
        do: {~r/(?<![\w.])#{directive.as}(?=[.{])/, to_string(name)}
  end

  defp pattern(name), do: ~r/(?<![\w.])#{Regex.escape(name)}(?!\w)/
end
