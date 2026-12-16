defmodule ElixirRefactor.Index.Call do
  @moduledoc """
  A reference to a function or type by name and arity.

  `form` is one of

    * `:call`
    * `:capture` - `&f/1`
    * `:delegate` - a `defdelegate` to the function
    * `:mfa` - `apply(M, :f, [])` or `{M, :f, []}`

  `module` is `:dynamic` if it is only known at runtime, and `nil` if the function was not found.
  `ref` is the module name in the code, and `import` the directive a local call goes through.
  `bare` is set for a piped or remote call without parentheses.
  """
  defstruct [
    :module,
    :name,
    :arity,
    :form,
    :ref,
    :import,
    :name_range,
    :range,
    :scope,
    bare: false
  ]

  @type t :: %__MODULE__{}

  @doc "Whether the call names no module."
  def local?(call), do: call.ref == nil and call.module != :dynamic
end
