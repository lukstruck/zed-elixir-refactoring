defmodule ElixirRefactor.Cursor do
  @moduledoc "Finds what a line of a file belongs to."

  alias ElixirRefactor.Function
  alias ElixirRefactor.FunctionCode
  alias ElixirRefactor.Index.ModuleDefinition
  alias ElixirRefactor.Project

  @doc "Returns the innermost module around a line."
  @spec module_at(Project.t(), String.t(), pos_integer()) ::
          {:ok, ModuleDefinition.t()} | {:error, String.t()}
  def module_at(project, path, line) do
    project.index.modules
    |> Enum.filter(fn %{range: {{first, _}, {last, _}}} = module ->
      module.path == path and line in first..last and is_list(module.name)
    end)
    |> Enum.max_by(& &1.range, fn -> nil end)
    |> case do
      nil -> {:error, "There is no module at #{path}:#{line}#{parse_error(project, path)}"}
      module -> {:ok, module}
    end
  end

  @doc "Returns the function whose clauses, specs, docs or comments are at a line."
  @spec function_at(Project.t(), String.t(), pos_integer()) ::
          {:ok, Function.t()} | {:error, String.t()}
  def function_at(project, path, line) do
    with {:ok, module} <- module_at(project, path, line) do
      project.index
      |> Function.all(module.name)
      |> Enum.find(&at_line?(&1, project, module, line))
      |> case do
        nil -> {:error, "There is no function at #{path}:#{line}"}
        function -> {:ok, function}
      end
    end
  end

  defp at_line?(function, project, module, line) do
    case FunctionCode.locate(project.files[module.path], project.index, module, function) do
      {:ok, ranges} -> Enum.any?(ranges, fn {first, last} -> line in first..last end)
      {:error, _} -> false
    end
  end

  defp parse_error(project, path) do
    case project.invalid do
      %{^path => why} -> ", because the file has a syntax error in #{why}"
      _ -> ""
    end
  end
end
