defmodule ElixirRefactor.Surroundings do
  @moduledoc """
  What names mean in the module that code is moved to.

  Grows with every directive that has to come along. `additions` are new directives, and
  `changes` are changes to existing imports.
  """

  alias ElixirRefactor.DirectiveEdits
  alias ElixirRefactor.Function
  alias ElixirRefactor.Index.Directive
  alias ElixirRefactor.Index.Facts
  alias ElixirRefactor.Index.ModuleDefinition
  alias ElixirRefactor.Index.ModuleRef
  alias ElixirRefactor.Index.Resolver
  alias ElixirRefactor.Index.Scope
  alias ElixirRefactor.Names

  @enforce_keys [:facts, :module, :scope]
  defstruct [:facts, :module, :scope, taken: MapSet.new(), additions: [], imports: []]

  @type t :: %__MODULE__{}

  @doc "Describes an existing module, or a new one if there is no definition."
  @spec new(Facts.t(), [atom()], ModuleDefinition.t() | nil) :: t()
  def new(facts, name, nil),
    do: %__MODULE__{facts: facts, module: name, scope: %Scope{module: name}}

  def new(facts, name, definition) do
    # An alias must not capture a name that is used without one.
    taken =
      for %{via: nil, written: [head | _]} = ref <- facts.module_refs,
          ref.scope.module == name and is_atom(head),
          into: MapSet.new(),
          do: head

    %__MODULE__{facts: facts, module: name, scope: definition.scope, taken: taken}
  end

  @doc """
  Returns how to write a module, given a reference to it from elsewhere and the directive that
  gave that its name.
  """
  @spec name(t(), ModuleRef.t(), Directive.t() | nil) :: {String.t(), t()}
  def name(surroundings, ref, directive) do
    scope = surroundings.scope

    cond do
      ref.module == surroundings.module and not ref.scope.quoted ->
        {"__MODULE__", surroundings}

      not ModuleRef.self?(ref) and
          match?(
            {module, _} when module == ref.module,
            Scope.resolve_segments(scope, ref.written)
          ) ->
        {Names.format(ref.written), surroundings}

      directive != nil and not aliased?(scope, ref.module) and
        not is_map_key(scope.aliases, directive.as) and directive.as not in surroundings.taken ->
        {Names.format(ref.written), add(surroundings, directive)}

      true ->
        {Names.name_in(scope, ref.module), surroundings}
    end
  end

  defp aliased?(scope, module),
    do: is_list(module) and Names.name_in(scope, module) not in full_names(module)

  defp full_names(module), do: [Names.format(module), "Elixir." <> Names.format(module)]

  @doc "Brings a directive along as it is."
  @spec add(t(), Directive.t()) :: t()
  def add(surroundings, directive) do
    %{
      surroundings
      | scope: Scope.add(surroundings.scope, directive),
        additions: [{directive.kind, DirectiveEdits.text(directive)} | surroundings.additions]
    }
  end

  @doc "Makes an imported function available, or fails if the name has another meaning."
  @spec import(t(), Directive.t(), {atom(), arity()}) :: {:ok, t()} | :error
  def import(%{module: module} = surroundings, %{module: module}, _function),
    do: {:ok, surroundings}

  def import(surroundings, %{module: module}, {name, arity} = function) do
    case providers(surroundings, function) do
      [] ->
        if Function.find(surroundings.facts, surroundings.module, name, arity),
          do: :error,
          else: {:ok, update_in(surroundings.imports, &[{module, function} | &1])}

      providers ->
        if module in providers, do: {:ok, surroundings}, else: :error
    end
  end

  defp providers(surroundings, function) do
    existing =
      for directive <- surroundings.scope.imports,
          Resolver.provides?(surroundings.facts, directive, function),
          do: directive.module

    existing ++ for {module, ^function} <- surroundings.imports, do: module
  end

  @doc "Whether the module already requires another one."
  @spec requires?(t(), Scope.module_name()) :: boolean()
  def requires?(%{scope: scope}, module),
    do: Enum.any?(scope.requires ++ scope.imports, &(&1.module == module))

  @doc "Returns the texts of new directives, and changes to existing ones."
  @spec directives(t()) :: {[String.t()], [{Directive.t(), DirectiveEdits.change()}]}
  def directives(surroundings) do
    imports =
      surroundings.imports
      |> Enum.group_by(&elem(&1, 0), &elem(&1, 1))
      |> Enum.sort()
      |> Enum.map(fn {module, functions} ->
        {existing_import(surroundings, module), module, Enum.sort(functions)}
      end)

    changes =
      for {%Directive{} = directive, _, functions} <- imports,
          do: {directive, extend(directive, functions)}

    added =
      for {nil, module, functions} <- imports do
        name = Names.name_in(surroundings.scope, module)
        {:import, DirectiveEdits.import_text(name, functions)}
      end

    texts =
      (Enum.reverse(surroundings.additions) ++ added)
      |> Enum.sort_by(&order/1)
      |> Enum.map(&elem(&1, 1))

    {texts, changes}
  end

  defp existing_import(%{scope: scope}, module),
    do: Enum.find(scope.imports, &(&1.module == module))

  defp extend(%{only: only}, functions) when is_list(only), do: {:only, only ++ functions}
  defp extend(%{except: except}, functions), do: {:except, (except || []) -- functions}

  defp order({kind, _}), do: Enum.find_index([:alias, :import, :require], &(&1 == kind))
end
