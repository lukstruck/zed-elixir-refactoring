defmodule ElixirRefactor.MoveFunction.Imports do
  @moduledoc "Makes imports of the source module follow the function."
  @behaviour ElixirRefactor.MoveFunction.Step

  alias ElixirRefactor.DirectiveEdits
  alias ElixirRefactor.Draft
  alias ElixirRefactor.Function
  alias ElixirRefactor.Index.Directive
  alias ElixirRefactor.MoveFunction.Move
  alias ElixirRefactor.Names
  alias ElixirRefactor.Templates

  @impl true
  def run(draft, move) do
    moved = move |> Move.functions() |> Enum.flat_map(&Function.signatures/1)

    for(d <- Move.remaining(move, :directives), source_import?(d, move), do: d)
    |> Enum.reduce(draft, fn directive, draft ->
      used = used(directive, move)

      draft
      |> import_target(directive, needed(directive, moved, used, move), move)
      |> trim(directive, moved, used, move)
    end)
  end

  defp source_import?(directive, move),
    do: directive.kind == :import and directive.module == move.source.name

  defp used(directive, move) do
    for %{import: %{id: id}} = call <- Move.remaining(move, :calls),
        id == directive.id,
        uniq: true,
        do: {call.name, call.arity}
  end

  defp needed(%{only: only}, moved, _used, _move) when is_list(only),
    do: Enum.filter(only, &(&1 in moved))

  defp needed(%{except: except, scope: scope}, moved, used, move) do
    moved
    |> Enum.reject(&(&1 in (except || [])))
    |> Enum.filter(fn {name, _} = function ->
      # The users of an import in quoted code are unknown.
      scope.quoted or function in used or Templates.mentions(move.project, scope.path, name) != []
    end)
  end

  defp import_target(draft, _directive, [], _move), do: draft

  defp import_target(draft, %{scope: scope} = directive, functions, move) do
    existing = existing_import(directive, move)

    cond do
      Move.in_target?(move, scope) and not scope.quoted ->
        draft

      existing == nil ->
        text = DirectiveEdits.import_text(Names.name_in(scope, move.target_name), functions)
        Draft.change(draft, directive, {:add, text})

      is_list(existing.only) ->
        Draft.change(draft, existing, {:only, Enum.uniq(existing.only ++ functions)})

      true ->
        draft
    end
  end

  defp existing_import(%{scope: scope}, move) do
    Enum.find(move.project.index.directives, fn other ->
      other.kind == :import and other.module == move.target_name and
        {other.scope.path, other.scope.module, other.scope.function} ==
          {scope.path, scope.module, scope.function}
    end)
  end

  defp trim(draft, %{only: only} = directive, moved, _used, _move) when is_list(only) do
    case Enum.reject(only, &(&1 in moved)) do
      ^only -> draft
      [] -> Draft.drop(draft, directive)
      kept -> Draft.change(draft, directive, {:only, kept})
    end
  end

  defp trim(draft, directive, moved, used, move) do
    except = directive.except || []

    cond do
      Directive.whole?(directive) and unused?(directive, moved, used, move) ->
        Draft.drop(draft, directive)

      Enum.any?(except, &(&1 in moved)) ->
        Draft.change(draft, directive, {:except, Enum.reject(except, &(&1 in moved))})

      true ->
        draft
    end
  end

  # An import that was not used before is none of our business.
  defp unused?(%{scope: scope}, moved, used, move) do
    used != [] and used -- moved == [] and not scope.quoted and
      not Templates.present?(move.project, scope.path)
  end
end
