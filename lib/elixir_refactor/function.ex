defmodule ElixirRefactor.Function do
  @moduledoc "A function or macro with all its clauses and default arguments."

  alias ElixirRefactor.Index.Call
  alias ElixirRefactor.Index.Definition
  alias ElixirRefactor.Index.Facts
  alias ElixirRefactor.Names
  alias ElixirRefactor.Project

  @enforce_keys [:module, :name, :min_arity, :arity, :kind]
  defstruct [:module, :name, :min_arity, :arity, :kind]

  @type t :: %__MODULE__{}

  @doc "Finds the function that can be called with the given number of arguments."
  @spec find(Facts.t(), [atom()], atom(), arity()) :: t() | nil
  def find(facts, module, name, arity) do
    covering =
      Enum.filter(
        facts.definitions,
        &(&1.module == module and Definition.covers?(&1, name, arity))
      )

    if covering != [] do
      clauses = Enum.max_by(covering, & &1.arity)
      min_arity = covering |> Enum.map(& &1.min_arity) |> Enum.min()

      %__MODULE__{
        module: module,
        name: name,
        arity: clauses.arity,
        min_arity: min_arity,
        kind: clauses.kind
      }
    end
  end

  @doc "Finds `name/arity` of a module, or explains why it is missing."
  @spec fetch(Project.t(), String.t(), String.t()) :: {:ok, t()} | {:error, String.t()}
  def fetch(project, module, function) do
    with {:ok, module} <- Names.parse(module),
         {:ok, {name, arity} = signature} <- Names.parse_function(function),
         {:ok, _} <- Project.fetch_module(project, module) do
      case find(project.index, module, name, arity) do
        nil ->
          {:error,
           "There is no function #{Names.format_function(signature)} in #{Names.format(module)}"}

        function ->
          {:ok, function}
      end
    end
  end

  @doc "Lists the functions of a module in source order."
  @spec all(Facts.t(), [atom()]) :: [t()]
  def all(facts, module) do
    for(d <- facts.definitions, d.module == module, do: find(facts, module, d.name, d.arity))
    |> Enum.uniq()
  end

  @doc "Whether the name and arity mean this function, within its module."
  @spec covers?(t(), atom(), arity()) :: boolean()
  def covers?(function, name, arity),
    do: function.name == name and arity in function.min_arity..function.arity

  @spec called_by?(t(), Call.t()) :: boolean()
  def called_by?(function, call) do
    call.module == function.module and covers?(function, call.name, call.arity) and
      not call.scope.type
  end

  @spec private?(t()) :: boolean()
  def private?(function), do: function.kind in [:defp, :defmacrop, :defguardp]

  @spec macro?(t()) :: boolean()
  def macro?(function), do: function.kind in [:defmacro, :defmacrop, :defguard, :defguardp]

  @doc "Every `{name, arity}` the function can be called with."
  def signatures(function),
    do: for(n <- function.min_arity..function.arity, do: {function.name, n})

  def format(function), do: Names.format_function({function.name, function.arity})
end
