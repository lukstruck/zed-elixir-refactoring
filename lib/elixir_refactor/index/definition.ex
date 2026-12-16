defmodule ElixirRefactor.Index.Definition do
  @moduledoc """
  One clause of a function or macro, a type, or a `@spec` or `@callback` about one.

  `kind` is the keyword that introduces it. Default arguments make it available with
  `min_arity` to `arity` arguments.
  """
  defstruct [:module, :path, :kind, :name, :arity, :min_arity, :name_range, :range]

  @type t :: %__MODULE__{}

  def covers?(definition, name, arity),
    do: definition.name == name and arity in definition.min_arity..definition.arity
end
