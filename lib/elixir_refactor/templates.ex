defmodule ElixirRefactor.Templates do
  @moduledoc "Searches embedded templates, whose code is not in the index."

  alias ElixirRefactor.Lines
  alias ElixirRefactor.Project

  @doc "Returns the lines of templates in a file that contain a word."
  @spec mentions(Project.t(), String.t(), atom()) :: [pos_integer()]
  def mentions(project, path, word) do
    pattern = ~r/(?<!\w)#{Regex.escape(to_string(word))}(?!\w)/
    lines = Lines.split(project.files[path])

    for %{kind: :template, scope: %{path: ^path}, range: {{first, _}, {last, _}}} <-
          project.index.texts,
        line <- first..last,
        Lines.at(lines, line) =~ pattern,
        do: line
  end
end
