defmodule ElixirRefactor.Mentions do
  @moduledoc "Changes function names in documentation."

  alias ElixirRefactor.Edit
  alias ElixirRefactor.Function
  alias ElixirRefactor.Index.Text
  alias ElixirRefactor.Names
  alias ElixirRefactor.Project
  alias ElixirRefactor.TextEdits

  @type replacement :: TextEdits.replacement()

  @doc "Replaces `Module.f/1`, and calls in examples if no other function has that name."
  @spec of_remote([Function.t()], [Function.t()], [atom()]) :: [replacement()]
  def of_remote(functions, all, target),
    do: remote(functions, all, &"#{Names.format(target)}.#{&1.name}")

  @doc "Adds a module to names like `f/1`, if they are in backticks."
  @spec of_local([Function.t()], [atom()]) :: [replacement()]
  def of_local(functions, module), do: local(functions, &"#{Names.format(module)}.#{&1.name}")

  @doc "Like `of_remote/3`, for a function that gets another name."
  @spec of_renamed_remote(Function.t(), [Function.t()], atom()) :: [replacement()]
  def of_renamed_remote(function, all, name),
    do: remote([function], all, &"#{Names.format(&1.module)}.#{name}")

  @doc "Like `of_local/2`, for a function that gets another name."
  @spec of_renamed_local(Function.t(), atom()) :: [replacement()]
  def of_renamed_local(function, name), do: local([function], fn _ -> to_string(name) end)

  defp remote(functions, all, naming) do
    for function <- functions,
        name = Regex.escape("#{Names.format(function.module)}.#{function.name}"),
        {suffix, replacement} <- forms(function, all, naming.(function)),
        do: {~r/(?<![\w.])#{name}#{suffix}/, replacement}
  end

  defp forms(function, all, new) do
    unique? = not Enum.any?(all, &(&1.name == function.name and &1 != function))

    arities =
      for {_, arity} <- Function.signatures(function), do: {"/#{arity}(?!\\d)", "#{new}/#{arity}"}

    if unique?, do: [{"\\(", new <> "("} | arities], else: arities
  end

  defp local(functions, naming) do
    for function <- functions, {name, arity} <- Function.signatures(function) do
      {~r/`#{Regex.escape("#{name}/#{arity}")}`/, "`#{naming.(function)}/#{arity}`"}
    end
  end

  @doc "Returns the edits to a text."
  @spec edits(Project.t(), Text.t(), [replacement()]) :: [Edit.t()]
  def edits(project, %{scope: %{path: path}, range: {{first, _}, {last, _}}}, replacements),
    do: TextEdits.build(project.files[path], {first, last}, replacements)
end
