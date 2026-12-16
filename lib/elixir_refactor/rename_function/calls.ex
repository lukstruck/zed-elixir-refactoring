defmodule ElixirRefactor.RenameFunction.Calls do
  @moduledoc "Renames the function where it is called, captured or delegated to."
  @behaviour ElixirRefactor.RenameFunction.Step

  alias ElixirRefactor.Draft
  alias ElixirRefactor.Edit
  alias ElixirRefactor.Function

  @impl true
  def run(draft, %{function: function, project: %{index: index}} = renaming) do
    for call <- index.calls, edit = edit(call, function, renaming.name), reduce: draft do
      draft -> Draft.edit(draft, call.scope.path, edit)
    end
  end

  defp edit(call, function, name) do
    cond do
      Function.called_by?(function, call) -> follow(call, name)
      delegates?(function, call) -> keep_target(call)
      true -> nil
    end
  end

  defp follow(%{form: :delegate, name_range: nil} = call, name), do: add_as(call, name)

  defp follow(%{form: form, name_range: range}, name) when form in [:delegate, :mfa],
    do: Edit.new(range, ":" <> name)

  defp follow(call, name), do: Edit.new(call.name_range, name)

  # Without `as`, a delegate calls the function of the same name.
  defp delegates?(function, %{form: :delegate, scope: scope}) do
    {name, arity} = scope.function
    scope.module == function.module and Function.covers?(function, name, arity)
  end

  defp delegates?(_function, _call), do: false

  defp keep_target(%{name_range: nil} = call), do: add_as(call, call.name)
  defp keep_target(_call), do: nil

  defp add_as(%{ref: %{range: {_, to}}}, name), do: Edit.insert(to, ", as: :#{name}")
end
