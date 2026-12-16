defmodule ElixirRefactor.Index.ModuleDefinition do
  @moduledoc """
  A `defmodule`, `defprotocol` or `defimpl`.

  `body` spans from its `do` to its `end`, or is `nil` for `do:`. `scope` is the one at the end
  of the body, and `outer` the one around the module.
  """
  defstruct [:name, :kind, :path, :range, :body, :scope, :outer, forms: []]

  @type t :: %__MODULE__{}
end
