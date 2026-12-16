defmodule ElixirRefactor.IndexCase do
  @moduledoc "Helpers to test index rules on a piece of code."
  use ExUnit.CaseTemplate

  alias ElixirRefactor.Index.Facts
  alias ElixirRefactor.Index.Scope
  alias ElixirRefactor.Index.Walker

  using do
    quote do
      import ElixirRefactor.IndexCase
      alias ElixirRefactor.Index.Rules
    end
  end

  def facts(code, rules, scope \\ []) do
    code
    |> Sourceror.parse_string!()
    |> Walker.walk(struct!(%Scope{path: "a.ex"}, scope), %Facts{}, rules)
    |> Facts.finish()
  end

  @doc "Picks fields of facts, to compare them without their positions."
  def pick(facts, fields),
    do: Enum.map(facts, fn fact -> Enum.map(fields, &Map.get(fact, &1)) end)
end
