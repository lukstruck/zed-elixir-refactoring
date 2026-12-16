defmodule ElixirRefactor.Syntax do
  @moduledoc "Reads positions and structure from Sourceror's syntax tree."

  alias ElixirRefactor.Edit

  @doc "Returns the range of a node without its comments, or `nil` if it has no position."
  @spec range(Macro.t()) :: Edit.range() | nil
  def range(node) do
    case node |> without_end_of_expression() |> Sourceror.get_range() do
      nil -> nil
      %{start: from, end: to} -> {position(from), position(to)}
    end
  end

  # It points behind the spaces before a comment, so it is not where the code ends.
  defp without_end_of_expression({name, meta, args}) when is_list(meta),
    do: {name, Keyword.delete(meta, :end_of_expression), args}

  defp without_end_of_expression(node), do: node

  @spec position(keyword()) :: Edit.position()
  def position(meta), do: {meta[:line], meta[:column]}

  @doc "Returns the range of a name that starts where `meta` points."
  @spec name_range(keyword(), atom() | String.t()) :: Edit.range()
  def name_range(meta, name) do
    {line, column} = position(meta)
    {{line, column}, {line, column + String.length(to_string(name))}}
  end

  @doc "Looks up a key in a quoted keyword list."
  @spec option(Macro.t(), atom()) :: Macro.t() | nil
  def option({:__block__, _, [opts]}, key) when is_list(opts), do: option(opts, key)

  def option(opts, key) when is_list(opts) do
    Enum.find_value(opts, fn
      {{:__block__, _, [^key]}, value} -> value
      _ -> nil
    end)
  end

  def option(_opts, _key), do: nil

  @doc "Splits a definition head into name, name position, arguments and guard."
  def split_head({:when, _, [head, guard]}), do: head |> split_head() |> put_elem(3, guard)
  def split_head({:__block__, _, [head]}), do: split_head(head)
  def split_head({name, meta, args}) when is_list(args), do: {name, meta, args, nil}
  def split_head({name, meta, _}), do: {name, meta, [], nil}
  def split_head(_), do: {nil, [], [], nil}

  @doc "Returns the expressions of a `do` block."
  @spec expressions(Macro.t() | nil) :: [Macro.t()]
  def expressions(nil), do: []
  def expressions({:__block__, _, [node]}) when not is_tuple(node), do: [node]
  def expressions({:__block__, _, nodes}), do: nodes
  def expressions(node), do: [node]
end
