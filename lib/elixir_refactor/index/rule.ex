defmodule ElixirRefactor.Index.Rule do
  @moduledoc """
  Knows one kind of syntax, and collects facts from it.

  A rule is responsible for the children of the nodes it handles, and visits them with `walk`.
  """

  alias ElixirRefactor.Index.Facts
  alias ElixirRefactor.Index.Scope

  @type walk :: (Macro.t(), Scope.t(), Facts.t() -> {Scope.t(), Facts.t()})

  @doc """
  Visits a node, returning the scope for the code after it, or `:skip` to leave the node to
  other rules.
  """
  @callback visit(Macro.t(), Scope.t(), Facts.t(), walk()) :: {Scope.t(), Facts.t()} | :skip

  @doc "Visits nodes that cannot affect the scope of their siblings."
  @spec isolated([Macro.t()], Scope.t(), Facts.t(), walk()) :: Facts.t()
  def isolated(nodes, scope, facts, walk) do
    Enum.reduce(nodes, facts, fn node, facts -> node |> walk.(scope, facts) |> elem(1) end)
  end

  @doc "Visits nodes that follow each other."
  @spec sequence([Macro.t()], Scope.t(), Facts.t(), walk()) :: {Scope.t(), Facts.t()}
  def sequence(nodes, scope, facts, walk) do
    Enum.reduce(nodes, {scope, facts}, fn node, {scope, facts} -> walk.(node, scope, facts) end)
  end
end
