defmodule ElixirRefactor.HideFunction.Checks do
  @moduledoc "Finds the reason why a function cannot be private."

  alias ElixirRefactor.Callbacks
  alias ElixirRefactor.Function
  alias ElixirRefactor.Project

  @spec run(Project.t(), Function.t()) :: :ok | {:error, String.t()}
  def run(project, function) do
    cond do
      Function.private?(function) ->
        refuse(function, "is already private")

      Function.macro?(function) ->
        refuse(function, "is a macro, and private ones only work below their definition")

      function.kind != :def ->
        refuse(function, "is defined with #{function.kind}, which has no private form")

      reason = Callbacks.reason(project, function) ->
        refuse(function, "must stay public, because #{reason}")

      use = outside_use(project.index, function) ->
        refuse(function, "is used in #{use} in a way that needs it to be public")

      true ->
        :ok
    end
  end

  defp refuse(function, reason), do: {:error, "#{Function.format(function)} #{reason}"}

  defp outside_use(index, function) do
    calls = for call <- index.calls, needs_public?(function, call), do: {call.scope, call.range}

    imports =
      for %{kind: :import, module: module, only: [_ | _] = only} = import <- index.directives,
          module == function.module,
          Enum.any?(only, fn {name, arity} -> Function.covers?(function, name, arity) end),
          do: {import.scope, import.range}

    case calls ++ imports do
      [{scope, {{line, _}, _}} | _] -> "#{scope.path}:#{line}"
      [] -> nil
    end
  end

  defp needs_public?(function, call) do
    if Function.called_by?(function, call),
      do: call.ref != nil or call.import != nil or call.form in [:delegate, :mfa],
      else: quoted?(function, call)
  end

  # Quoted code of the module usually ends up in other ones.
  defp quoted?(function, %{module: nil, scope: scope} = call) do
    scope.quoted and scope.module == function.module and
      Function.covers?(function, call.name, call.arity)
  end

  defp quoted?(_function, _call), do: false
end
