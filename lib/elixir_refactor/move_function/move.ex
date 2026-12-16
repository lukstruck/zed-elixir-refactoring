defmodule ElixirRefactor.MoveFunction.Move do
  @moduledoc """
  What is moved, and where to.

  `target` is `nil` if the module has to be created at `target_path`. `ranges` are the lines that
  leave the source module, including the `helper_ranges` of private functions that move along.
  """

  alias ElixirRefactor.Function
  alias ElixirRefactor.FunctionCode
  alias ElixirRefactor.Index.Call
  alias ElixirRefactor.Names
  alias ElixirRefactor.Project

  @enforce_keys [:project, :function, :source, :target_name, :target_path]
  defstruct [
    :project,
    :function,
    :source,
    :target,
    :target_name,
    :target_path,
    helpers: [],
    ranges: [],
    helper_ranges: []
  ]

  @type t :: %__MODULE__{}

  @doc "Looks up what the names mean."
  @spec new(Project.t(), String.t(), String.t(), String.t()) :: {:ok, t()} | {:error, String.t()}
  def new(project, source, function, target) do
    with {:ok, source_name} <- Names.parse(source),
         {:ok, {name, arity}} <- Names.parse_function(function),
         {:ok, target_name} <- Names.parse(target),
         {:ok, source} <- fetch_module(project, source_name),
         {:ok, function} <- fetch_function(project, source, name, arity),
         {:ok, ranges} <- locate(project, source, function) do
      target = find_module(project, target_name)

      {:ok,
       %__MODULE__{
         project: project,
         function: function,
         source: source,
         target: target,
         target_name: target_name,
         target_path:
           if(target,
             do: target.path,
             else: Names.sibling_path(source_name, source.path, target_name)
           ),
         ranges: ranges
       }}
    end
  end

  @doc "Finds the lines of a function of the source module."
  def locate(project, source, function) do
    text = project.files[source.path]

    with {:error, line} <- FunctionCode.locate(text, project.index, source, function) do
      {:error,
       "#{Function.format(function)} cannot be separated from the code around it at " <>
         "#{source.path}:#{line}"}
    end
  end

  @doc "Moves a private function along."
  @spec add_helper(t(), Function.t(), [{pos_integer(), pos_integer()}]) :: t()
  def add_helper(move, function, ranges) do
    %{
      move
      | helpers: move.helpers ++ [function],
        ranges: Enum.sort(move.ranges ++ ranges),
        helper_ranges: Enum.sort(move.helper_ranges ++ ranges)
    }
  end

  defp fetch_module(project, name) do
    case {find_module(project, name), Map.keys(project.invalid)} do
      {nil, []} ->
        {:error, "There is no module #{Names.format(name)}"}

      {nil, invalid} ->
        {:error,
         "There is no module #{Names.format(name)}, but there are syntax errors in " <>
           Enum.join(invalid, ", ")}

      {module, _} ->
        {:ok, module}
    end
  end

  defp find_module(project, name), do: Enum.find(project.index.modules, &(&1.name == name))

  defp fetch_function(project, source, name, arity) do
    case Function.find(project.index, source.name, name, arity) do
      nil ->
        {:error,
         "There is no function #{Names.format_function({name, arity})} in " <>
           Names.format(source.name)}

      function ->
        {:ok, function}
    end
  end

  @doc "All functions that are moved."
  @spec functions(t()) :: [Function.t()]
  def functions(move), do: [move.function | move.helpers]

  @doc "Whether a call goes to a function that is moved."
  @spec calls_moved?(t(), Call.t()) :: boolean()
  def calls_moved?(move, call), do: Enum.any?(functions(move), &Function.called_by?(&1, call))

  @doc "Whether a call goes to a function or type that is in the target module after the move."
  @spec reaches_target?(t(), Call.t()) :: boolean()
  def reaches_target?(move, call),
    do: calls_moved?(move, call) or (call.module == move.target_name and defined?(move, call))

  defp defined?(move, %{scope: %{type: true}} = call) do
    Enum.any?(
      move.project.index.types,
      &({&1.module, &1.name, &1.arity} == {call.module, call.name, call.arity})
    )
  end

  defp defined?(move, call),
    do: Function.find(move.project.index, call.module, call.name, call.arity) != nil

  @doc "Whether a fact from the index is part of the moved code."
  @spec inside?(t(), %{scope: map(), range: tuple()}) :: boolean()
  def inside?(move, %{scope: %{path: path}, range: {{line, _}, _}}),
    do: path == move.source.path and Enum.any?(move.ranges, fn {a, b} -> line in a..b end)

  @doc "Whether code in a scope belongs to the target module."
  @spec in_target?(t(), map()) :: boolean()
  def in_target?(move, scope), do: scope.module == move.target_name

  @doc "Returns the facts of a kind that are in the moved code."
  @spec moved(t(), atom()) :: list()
  def moved(move, kind),
    do: move.project.index |> Map.fetch!(kind) |> Enum.filter(&inside?(move, &1))

  @doc "Returns the facts of a kind that are not in the moved code."
  @spec remaining(t(), atom()) :: list()
  def remaining(move, kind),
    do: move.project.index |> Map.fetch!(kind) |> Enum.reject(&inside?(move, &1))

  @spec title(t()) :: String.t()
  def title(move) do
    "Move #{Function.format(move.function)} from #{Names.format(move.source.name)} " <>
      "to #{Names.format(move.target_name)}"
  end
end
