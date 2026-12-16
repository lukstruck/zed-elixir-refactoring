defmodule ElixirRefactor.Index.Scope do
  @moduledoc """
  What names mean at some point in a file.

  Modules are lists of atoms (`[:My, :App]`), or a plain atom for Erlang modules.
  """

  alias ElixirRefactor.Index.Directive

  defstruct path: nil,
            module: nil,
            aliases: %{},
            imports: [],
            requires: [],
            quoted: false,
            function: nil,
            type: false

  @type module_name :: [atom()] | atom()
  @type t :: %__MODULE__{}

  @doc """
  Resolves a node that names a module.

  Returns the module, or `nil` if it is not known statically, and the id of the `alias` that
  gives the name its meaning.
  """
  @spec resolve(t(), Macro.t()) :: {module_name() | nil, Directive.id() | nil}
  def resolve(scope, {:__aliases__, _, segments}), do: resolve_segments(scope, segments)

  def resolve(scope, {:__MODULE__, _, context}) when not is_list(context),
    do: {scope.module, nil}

  def resolve(_scope, {:__block__, _, [module]}) when is_atom(module) and module != nil do
    case Atom.to_string(module) do
      "Elixir." <> name -> {name |> String.split(".") |> Enum.map(&String.to_atom/1), nil}
      _ -> {module, nil}
    end
  end

  def resolve(_scope, _node), do: {nil, nil}

  @doc "Resolves the segments of a written module name."
  def resolve_segments(scope, [{:__MODULE__, _, _} | rest]), do: {join(scope.module, rest), nil}
  def resolve_segments(_scope, [:"Elixir" | rest]), do: {rest, nil}

  def resolve_segments(scope, [head | rest]) when is_atom(head) do
    case scope.aliases do
      %{^head => {module, id}} -> {join(module, rest), id}
      _ -> {join([head], rest), nil}
    end
  end

  def resolve_segments(_scope, _segments), do: {nil, nil}

  @doc "Appends segments to a module name."
  @spec join(module_name() | nil, [atom()]) :: module_name() | nil
  def join(module, []), do: module

  def join(module, rest) when is_list(module),
    do: if(Enum.all?(rest, &is_atom/1), do: module ++ rest)

  def join(_module, _rest), do: nil

  @doc "Enters a module definition. A nested module is also aliased in the surrounding scope."
  @spec define(t(), Macro.t()) :: {module_name() | nil, t()}
  def define(scope, {:__aliases__, _, [:"Elixir" | rest]}), do: {rest, scope}

  def define(%{module: outer} = scope, {:__aliases__, _, [head | _] = segments})
      when is_list(outer) and is_atom(head) do
    {outer ++ segments, put_in(scope.aliases[head], {outer ++ [head], nil})}
  end

  def define(scope, node), do: {scope |> resolve(node) |> elem(0), scope}

  @doc "Brings a directive into effect."
  @spec add(t(), Directive.t()) :: t()
  def add(scope, %Directive{kind: :alias} = directive), do: add_alias(scope, directive)

  def add(scope, %Directive{kind: :import} = directive),
    do: %{scope | imports: [directive | scope.imports]}

  def add(scope, %Directive{} = directive) do
    scope = %{scope | requires: [directive | scope.requires]}
    if directive.explicit_as, do: add_alias(scope, directive), else: scope
  end

  defp add_alias(scope, directive),
    do: put_in(scope.aliases[directive.as], {directive.module, directive.id})
end
