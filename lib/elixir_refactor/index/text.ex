defmodule ElixirRefactor.Index.Text do
  @moduledoc """
  Text in the code that names things the index does not see, or that must be kept as it is:
  a `:doc`, a `:template` (`~H`), or a `:multiline` string that is not a heredoc.
  """
  defstruct [:kind, :range, :scope]

  @type t :: %__MODULE__{}
end
