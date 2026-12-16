defmodule ElixirRefactor.Index.Facts do
  @moduledoc "Everything the index knows about a set of files."

  defstruct modules: [],
            definitions: [],
            types: [],
            directives: [],
            calls: [],
            module_refs: [],
            attributes: [],
            texts: []

  @type t :: %__MODULE__{}

  @spec add(t(), atom(), struct()) :: t()
  def add(facts, kind, fact), do: Map.update!(facts, kind, &[fact | &1])

  @doc "Puts facts in source order, after they were added one by one."
  @spec finish(t()) :: t()
  def finish(facts) do
    struct(
      __MODULE__,
      for({kind, list} <- Map.from_struct(facts), do: {kind, Enum.reverse(list)})
    )
  end
end
