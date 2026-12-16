defmodule ElixirRefactor.MoveFunction.Callers do
  @moduledoc "Makes calls that name the source module, or are local to it, go to the target."
  @behaviour ElixirRefactor.MoveFunction.Step

  alias ElixirRefactor.CallEdits
  alias ElixirRefactor.Draft
  alias ElixirRefactor.Index.ModuleRef
  alias ElixirRefactor.MoveFunction.Move
  alias ElixirRefactor.Names

  @impl true
  def run(draft, move) do
    for(call <- Move.remaining(move, :calls), Move.calls_moved?(move, call), do: call)
    |> Enum.reduce(draft, &follow(&1, move, &2))
  end

  # The directive changes instead.
  defp follow(%{import: %{}}, _move, draft), do: draft

  defp follow(call, move, draft) do
    cond do
      # In quoted code, `__MODULE__` is the module that the code ends up in.
      call.ref != nil and call.ref.scope.quoted and ModuleRef.self?(call.ref) ->
        draft

      Move.in_target?(move, call.scope) and not call.scope.quoted ->
        draft |> edit(call, CallEdits.to_local(call)) |> release(call)

      true ->
        {name, draft} = name(call, move, draft)
        draft |> edit(call, CallEdits.to_remote(call, name)) |> release(call)
    end
  end

  defp edit(draft, call, edits),
    do: Enum.reduce(edits, draft, &Draft.edit(&2, call.scope.path, &1))

  defp release(draft, %{ref: nil}), do: draft
  defp release(draft, %{ref: ref}), do: Draft.release(draft, ref)

  # Where the source has an alias, the target gets one as well.
  defp name(call, %{target_name: target} = move, draft) do
    directive = source_alias(call, move)

    if directive && can_alias?(target, call, move) do
      text = "alias " <> Names.name_in(directive.scope, target)
      {Names.format([List.last(target)]), Draft.change(draft, directive, {:add, text})}
    else
      {Names.name_in(call.scope, target), draft}
    end
  end

  defp source_alias(%{ref: %{via: id}}, move) when id != nil do
    Enum.find(
      move.project.index.directives,
      &(&1.id == id and &1.kind == :alias and &1.module == move.source.name)
    )
  end

  defp source_alias(_call, _move), do: nil

  defp can_alias?([_], _call, _move), do: false

  defp can_alias?(target, %{scope: %{path: path, aliases: aliases}}, move) do
    as = List.last(target)
    index = move.project.index

    not Enum.any?(aliases, fn {name, {module, _}} -> name == as or module == target end) and
      not Enum.any?(
        index.directives,
        &(&1.scope.path == path and &1.kind == :alias and &1.as == as and &1.module != target)
      ) and
      not Enum.any?(
        index.module_refs,
        &(&1.scope.path == path and &1.via == nil and match?([^as | _], &1.written) and
            &1.role == :plain)
      )
  end
end
