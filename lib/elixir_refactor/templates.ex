defmodule ElixirRefactor.Templates do
  @moduledoc "Searches embedded templates, whose code is not in the index."

  alias ElixirRefactor.Lines
  alias ElixirRefactor.Project

  @doc "Whether a file has templates."
  @spec present?(Project.t(), String.t()) :: boolean()
  def present?(project, path), do: Enum.any?(project.index.texts, &template?(&1, path))

  @doc "Returns the lines of templates in a file that contain a word."
  @spec mentions(Project.t(), String.t(), atom()) :: [pos_integer()]
  def mentions(project, path, word) do
    pattern = ~r/(?<!\w)#{Regex.escape(to_string(word))}(?!\w)/
    lines = Lines.split(project.files[path])

    for %{range: {{first, _}, {last, _}}} = text <- project.index.texts,
        template?(text, path),
        line <- first..last,
        Lines.at(lines, line) =~ pattern,
        do: line
  end

  defp template?(text, path), do: text.kind == :template and text.scope.path == path
end
