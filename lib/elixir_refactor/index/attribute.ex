defmodule ElixirRefactor.Index.Attribute do
  @moduledoc "A `:read` or `:write` of a module attribute."
  defstruct [:name, :kind, :range, :scope]

  @type t :: %__MODULE__{}
end
