defmodule ElixirRefactor.Index do
  @moduledoc """
  Finds modules, functions, directives and references in a set of parsed files.

  To index more syntax, add a module that implements `ElixirRefactor.Index.Rule`.
  """

  alias ElixirRefactor.Index.Facts
  alias ElixirRefactor.Index.Resolver
  alias ElixirRefactor.Index.Rules
  alias ElixirRefactor.Index.Scope
  alias ElixirRefactor.Index.Walker

  # The first rule that knows a node handles it, so specific rules go before `Calls`.
  @rules [
    Rules.Modules,
    Rules.Directives,
    Rules.References,
    Rules.Definitions,
    Rules.Attributes,
    Rules.Texts,
    Rules.Calls
  ]

  @spec build([{path :: String.t(), Macro.t()}]) :: Facts.t()
  def build(asts) do
    asts
    |> Enum.reduce(%Facts{}, fn {path, ast}, facts ->
      Walker.walk(ast, %Scope{path: path}, facts, @rules)
    end)
    |> Facts.finish()
    |> Resolver.resolve()
  end
end
