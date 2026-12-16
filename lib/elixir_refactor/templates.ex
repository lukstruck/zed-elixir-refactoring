defmodule ElixirRefactor.Templates do
  @moduledoc "Searches templates, whose code is not in the index."

  alias ElixirRefactor.Lines
  alias ElixirRefactor.Project

  @extensions [".heex", ".eex", ".leex"]

  @doc "Whether a file is a template, or embeds one."
  @spec present?(Project.t(), String.t()) :: boolean()
  def present?(project, path), do: ranges(project, path) != []

  @doc "Returns the lines of templates in a file that contain a word."
  @spec mentions(Project.t(), String.t(), atom()) :: [pos_integer()]
  def mentions(project, path, word),
    do: matches(project, path, ~r/(?<!\w)#{Regex.escape(to_string(word))}(?!\w)/)

  @doc "Returns the lines of templates in a file that match a pattern."
  @spec matches(Project.t(), String.t(), Regex.t()) :: [pos_integer()]
  def matches(project, path, pattern) do
    for {first, last} <- ranges(project, path),
        line <- Lines.matching(project.files[path], pattern),
        line in first..last,
        do: line
  end

  @doc "Returns the lines of the templates in a file."
  @spec ranges(Project.t(), String.t()) :: [Lines.range()]
  def ranges(project, path) do
    if Path.extname(path) in @extensions,
      do: [{1, project.files[path] |> String.split("\n") |> length()}],
      else:
        for(
          %{range: {{first, _}, {last, _}}} = text <- project.index.texts,
          template?(text, path),
          do: {first, last}
        )
  end

  defp template?(text, path), do: text.kind == :template and text.scope.path == path
end
