defmodule ElixirRefactor.HideFunction.Docs do
  @moduledoc "Turns the `@doc` of a function into a comment, since private functions have none."

  alias ElixirRefactor.Edit
  alias ElixirRefactor.Function
  alias ElixirRefactor.FunctionCode
  alias ElixirRefactor.Project
  alias ElixirRefactor.Syntax

  @spec edits(Project.t(), Function.t()) ::
          {:ok, [{path :: String.t(), Edit.t()}]} | {:error, String.t()}
  def edits(project, function) do
    module = Project.find_module(project, function.module)

    case FunctionCode.locate(project.files[module.path], project.index, module, function) do
      {:ok, ranges} ->
        {:ok,
         for {:@, _, [{:doc, _, [value]}]} = form <- module.forms,
             {{line, column}, {last, _}} = Syntax.range(form),
             Enum.any?(ranges, fn {from, to} -> line in from..to end) do
           {module.path, Edit.new({{line, 1}, {last + 1, 1}}, comment(value, column - 1))}
         end}

      {:error, line} ->
        {:error,
         "#{Function.format(function)} shares line #{line} of #{module.path} with other code"}
    end
  end

  defp comment({:__block__, _, [text]}, indentation) when is_binary(text) do
    for line <- text |> String.trim_trailing() |> String.split("\n"), into: "" do
      String.duplicate(" ", indentation) <> String.trim_trailing("# " <> line) <> "\n"
    end
  end

  # `false`, metadata, or text that is only known when compiling.
  defp comment(_value, _indentation), do: ""
end
