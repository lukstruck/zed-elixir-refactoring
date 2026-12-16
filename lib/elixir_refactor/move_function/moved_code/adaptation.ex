defmodule ElixirRefactor.MoveFunction.MovedCode.Adaptation do
  @moduledoc "Collects what has to change for the moved code to mean the same in the target."

  alias ElixirRefactor.Draft
  alias ElixirRefactor.Edit
  alias ElixirRefactor.Index.Directive
  alias ElixirRefactor.MoveFunction.Move
  alias ElixirRefactor.Names
  alias ElixirRefactor.Surroundings

  @enforce_keys [:move, :draft, :surroundings]
  defstruct [:move, :draft, :surroundings, edits: []]

  @type t :: %__MODULE__{}

  @callback run(t()) :: t()

  @spec new(Draft.t(), Move.t()) :: t()
  def new(draft, move) do
    surroundings = Surroundings.new(move.project.index, move.target_name, move.target)
    %__MODULE__{draft: draft, move: move, surroundings: surroundings}
  end

  @spec edit(t(), [Edit.t()]) :: t()
  def edit(adaptation, edits), do: update_in(adaptation.edits, &(&1 ++ edits))

  @doc "Returns how to write a module in the target."
  @spec name(t(), [atom()] | atom()) :: String.t()
  def name(adaptation, module), do: Names.name_in(adaptation.surroundings.scope, module)

  @doc "Brings a directive along."
  @spec add(t(), Directive.t()) :: t()
  def add(adaptation, directive),
    do: update_in(adaptation.surroundings, &Surroundings.add(&1, directive))

  @doc "Warns about something in the moved code."
  @spec warn(t(), %{scope: map(), range: tuple()}, String.t()) :: t()
  def warn(adaptation, %{scope: %{path: path}, range: {{line, _}, _}}, message),
    do: update_in(adaptation.draft, &Draft.warn(&1, path, line, message))
end
