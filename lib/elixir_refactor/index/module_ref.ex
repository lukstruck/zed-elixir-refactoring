defmodule ElixirRefactor.Index.ModuleRef do
  @moduledoc """
  A module name in the code.

  `via` is the id of the alias the name goes through. `role` tells names in directives and
  definitions, which follow rules of their own, from `:plain` ones.
  """
  defstruct [:module, :written, :via, :range, :scope, role: :plain]

  @type t :: %__MODULE__{}

  @doc "Whether the name starts with `__MODULE__`."
  def self?(ref), do: match?([{:__MODULE__, _, _} | _], ref.written)
end
