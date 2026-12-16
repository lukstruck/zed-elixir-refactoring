defmodule ElixirRefactor.Index.Rules.References do
  @moduledoc "Module names, and code in `quote`, where names may mean something else later."
  @behaviour ElixirRefactor.Index.Rule

  alias ElixirRefactor.Index.Facts
  alias ElixirRefactor.Index.ModuleRef
  alias ElixirRefactor.Index.Rule
  alias ElixirRefactor.Index.Scope
  alias ElixirRefactor.Syntax

  @impl true
  def visit({:quote, _, [_ | _] = args}, scope, facts, walk),
    do: {scope, Rule.isolated(args, %{scope | quoted: true}, facts, walk)}

  # This code runs in the module itself.
  def visit({kind, _, [_] = args}, scope, facts, walk)
      when kind in [:unquote, :unquote_splicing],
      do: {scope, Rule.isolated(args, %{scope | quoted: false}, facts, walk)}

  def visit({:__aliases__, _, segments} = node, scope, facts, walk) do
    case build(node, scope) do
      nil -> {scope, Rule.isolated(segments, scope, facts, walk)}
      ref -> {scope, Facts.add(facts, :module_refs, ref)}
    end
  end

  def visit({:__MODULE__, _, context} = node, scope, facts, _walk) when not is_list(context) do
    case build(node, scope) do
      nil -> {scope, facts}
      ref -> {scope, Facts.add(facts, :module_refs, ref)}
    end
  end

  def visit(_node, _scope, _facts, _walk), do: :skip

  @doc "Builds a reference from a node, or returns `nil` if it does not name a known module."
  @spec build(Macro.t(), Scope.t(), term()) :: ModuleRef.t() | nil
  def build(node, scope, role \\ :plain)

  def build({:unquote, _, [node]}, scope, role), do: build(node, %{scope | quoted: false}, role)

  def build(node, scope, role) do
    with {module, via} when module != nil <- Scope.resolve(scope, node) do
      %ModuleRef{
        module: module,
        written: written(node),
        via: via,
        range: Syntax.range(node),
        scope: scope,
        role: role
      }
    else
      _ -> nil
    end
  end

  defp written({:__aliases__, _, segments}), do: segments
  defp written({:__MODULE__, _, _} = node), do: [node]
  defp written({:__block__, _, _}), do: []
end
