defmodule ElixirRefactor.Unseen do
  @moduledoc "Finds possible uses of a function that a refactoring cannot change safely."

  alias ElixirRefactor.Function
  alias ElixirRefactor.Lines
  alias ElixirRefactor.Project
  alias ElixirRefactor.Templates

  @type use_ :: {path :: String.t(), line :: pos_integer(), message :: String.t()}

  @spec uses(Project.t(), Function.t()) :: [use_()]
  def uses(project, function),
    do: dynamic(project, function) ++ templates(project, function) ++ invalid(project, function)

  defp dynamic(project, function) do
    for %{module: :dynamic} = call <- project.index.calls,
        Function.covers?(function, call.name, call.arity) do
      {{line, _}, _} = call.range

      {call.scope.path, line,
       "#{Function.format(function)} may be called through a variable here"}
    end
  end

  defp templates(project, function) do
    for path <- paths(project),
        line <- Templates.matches(project, path, pattern(function)),
        do: {path, line, "the template may use #{Function.format(function)}"}
  end

  defp invalid(project, function) do
    for path <- paths(project),
        is_map_key(project.invalid, path),
        line <- Lines.matching(project.files[path], pattern(function)),
        do: {path, line, "syntax error in this file, which may use #{Function.format(function)}"}
  end

  defp paths(project), do: project.files |> Map.keys() |> Enum.sort()

  # A component, a remote call, or a local call, but no definition.
  defp pattern(function) do
    name = function.name |> to_string() |> Regex.escape()

    ~r/<\.#{name}(?![\w?!])|\b#{List.last(function.module)}\.#{name}(?![\w?!])|(?<![\w.])(?<!def )(?<!defp )#{name}\(/
  end
end
