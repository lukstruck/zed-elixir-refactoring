defmodule ElixirRefactor.Mentions do
  @moduledoc "Changes function names in documentation."

  alias ElixirRefactor.Edit
  alias ElixirRefactor.Function
  alias ElixirRefactor.Index.Text
  alias ElixirRefactor.Lines
  alias ElixirRefactor.Names
  alias ElixirRefactor.Project

  @type replacement :: {Regex.t(), String.t()}

  @doc "Replaces `Module.f/1`, and calls in examples if no other function has that name."
  @spec of_remote([Function.t()], [Function.t()], [atom()]) :: [replacement()]
  def of_remote(functions, all, target) do
    for function <- functions,
        name = Regex.escape("#{Names.format(function.module)}.#{function.name}"),
        new = "#{Names.format(target)}.#{function.name}",
        {suffix, replacement} <- forms(function, all, new),
        do: {~r/(?<![\w.])#{name}#{suffix}/, replacement}
  end

  defp forms(function, all, new) do
    unique? = not Enum.any?(all, &(&1.name == function.name and &1 != function))

    arities =
      for {_, arity} <- Function.signatures(function), do: {"/#{arity}(?!\\d)", "#{new}/#{arity}"}

    if unique?, do: [{"\\(", new <> "("} | arities], else: arities
  end

  @doc "Adds a module to names like `f/1`, if they are in backticks."
  @spec of_local([Function.t()], [atom()]) :: [replacement()]
  def of_local(functions, module) do
    for function <- functions, {name, arity} <- Function.signatures(function) do
      {~r/`#{Regex.escape("#{name}/#{arity}")}`/, "`#{Names.format(module)}.#{name}/#{arity}`"}
    end
  end

  @doc "Returns the edits to a text."
  @spec edits(Project.t(), Text.t(), [replacement()]) :: [Edit.t()]
  def edits(project, %{scope: %{path: path}, range: {{first, _}, {last, _}}}, replacements) do
    lines = Lines.split(project.files[path])

    for line <- first..last,
        text = Lines.at(lines, line),
        {pattern, replacement} <- replacements,
        [{start, length}] <- Regex.scan(pattern, text, return: :index) do
      from = column(text, start)
      Edit.new({{line, from}, {line, column(text, start + length)}}, replacement)
    end
  end

  defp column(text, offset), do: (text |> binary_part(0, offset) |> String.length()) + 1
end
