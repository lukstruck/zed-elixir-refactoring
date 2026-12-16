defmodule ElixirRefactor.Names do
  @moduledoc "Converts between module names as text and as used by the index."

  alias ElixirRefactor.Index.Scope

  @doc "Parses a module name a person typed."
  @spec parse(String.t()) :: {:ok, [atom()]} | {:error, String.t()}
  def parse(text) do
    if text =~ ~r/^[A-Z]\w*(\.[A-Z]\w*)*$/,
      do: {:ok, segments(text)},
      else: {:error, "#{inspect(text)} is not a module name"}
  end

  @spec format(Scope.module_name()) :: String.t()
  def format(module) when is_list(module), do: Enum.join(module, ".")
  def format(module), do: inspect(module)

  @doc "Parses `name/arity`."
  @spec parse_function(String.t()) :: {:ok, {atom(), arity()}} | {:error, String.t()}
  def parse_function(text) do
    case Regex.run(~r/^(.+)\/(\d+)$/, text) do
      [_, name, arity] -> {:ok, {String.to_atom(name), String.to_integer(arity)}}
      nil -> {:error, "#{inspect(text)} is not a function, expected name/arity"}
    end
  end

  @spec format_function({atom(), arity()}) :: String.t()
  def format_function({name, arity}), do: "#{name}/#{arity}"

  @doc "Returns the shortest way to name a module that the scope allows."
  @spec name_in(Scope.t(), Scope.module_name()) :: String.t()
  def name_in(_scope, module) when is_atom(module), do: format(module)

  def name_in(scope, module) do
    case longest_alias(scope, module) do
      {as, aliased} -> format([as | Enum.drop(module, length(aliased))])
      nil when is_map_key(scope.aliases, hd(module)) -> "Elixir." <> format(module)
      nil -> format(module)
    end
  end

  defp longest_alias(scope, module) do
    scope.aliases
    |> Enum.map(fn {as, {aliased, _id}} -> {as, aliased} end)
    |> Enum.filter(fn {_, aliased} -> is_list(aliased) and List.starts_with?(module, aliased) end)
    |> Enum.max_by(fn {_, aliased} -> length(aliased) end, fn -> nil end)
  end

  @doc "Returns the conventional file name of a module."
  @spec file_name(Scope.module_name()) :: String.t()
  def file_name(module), do: module |> format() |> Macro.underscore()

  @doc """
  Returns where a module belongs, given another module and its file.

  If that file follows the naming convention, so does the result. Otherwise it is in the same
  directory.
  """
  @spec sibling_path(Scope.module_name(), String.t(), Scope.module_name()) :: String.t()
  def sibling_path(module, path, new_module) do
    extension = Path.extname(path)
    suffix = file_name(module) <> extension

    if ("/" <> path) |> String.ends_with?("/" <> suffix),
      do: String.replace_suffix(path, suffix, file_name(new_module) <> extension),
      else:
        String.replace_suffix(
          path,
          Path.basename(path),
          file_name([List.last(new_module)]) <> extension
        )
  end

  defp segments(text), do: text |> String.split(".") |> Enum.map(&String.to_atom/1)
end
