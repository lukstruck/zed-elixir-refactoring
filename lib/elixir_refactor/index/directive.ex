defmodule ElixirRefactor.Index.Directive do
  @moduledoc """
  An `alias`, `import`, `require` or `use`.

  `alias A.{B, C}` yields one directive per entry, each with its own `entry` node. `only` and
  `except` are lists of `{name, arity}`, or `nil` if not given.
  """

  @enforce_keys [:id, :kind, :module]
  defstruct [
    :id,
    :kind,
    :module,
    :as,
    :only,
    :except,
    :node,
    :entry,
    :range,
    :scope,
    explicit_as: false
  ]

  @type id :: {path :: String.t(), line :: pos_integer(), column :: pos_integer()}
  @type t :: %__MODULE__{}

  @doc "Whether an import names its functions, or brings in all of them."
  def whole?(directive), do: directive.only == nil and directive.except == nil
end
