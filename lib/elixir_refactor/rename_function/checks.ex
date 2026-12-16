defmodule ElixirRefactor.RenameFunction.Checks do
  @moduledoc "Finds the reason why a function cannot get a name."

  alias ElixirRefactor.Callbacks
  alias ElixirRefactor.Function
  alias ElixirRefactor.Index.Definition
  alias ElixirRefactor.Index.Resolver
  alias ElixirRefactor.Names
  alias ElixirRefactor.RenameFunction.Renaming

  @spec run(Renaming.t()) :: :ok | {:error, String.t()}
  def run(renaming) do
    checks = [&same/1, &name/1, &operator/1, &callback/1, &built_in/1, &taken/1, &imported/1]

    Enum.find_value(checks, :ok, fn check ->
      if reason = check.(renaming), do: {:error, reason}
    end)
  end

  defp same(%{function: function, name: name}) do
    if to_string(function.name) == name, do: "#{Function.format(function)} already has that name"
  end

  @reserved ~w(when and or not in fn do end catch rescue after else true false nil)

  defp name(%{name: name}) do
    if not (name =~ ~r/^[a-z_]\w*[?!]?$/) or name in @reserved,
      do: "#{inspect(name)} is not a function name"
  end

  defp operator(%{function: function}) do
    if Macro.classify_atom(function.name) != :identifier,
      do: "The name of #{Function.format(function)} is not an ordinary one"
  end

  defp callback(%{project: project, function: function}) do
    if reason = Callbacks.reason(project, function),
      do: "#{Function.format(function)} must keep its name, because #{reason}"
  end

  defp built_in(renaming) do
    Enum.find_value(signatures(renaming), fn {name, arity} = signature ->
      if Resolver.built_in?(name, arity),
        do: "#{Names.format_function(signature)} is part of Elixir's Kernel"
    end)
  end

  defp taken(%{function: function} = renaming),
    do: defined_in(renaming, function.module)

  # Imported calls must not become calls to a function of the importing module.
  defp imported(%{project: %{index: index}, function: function} = renaming) do
    Enum.find_value(index.calls, fn call ->
      if call.import && Function.called_by?(function, call),
        do: defined_in(renaming, call.scope.module)
    end)
  end

  defp defined_in(%{project: %{index: index}} = renaming, module) do
    Enum.find_value(index.definitions, fn definition ->
      if definition.module == module and
           Enum.any?(signatures(renaming), fn {n, a} -> Definition.covers?(definition, n, a) end) do
        "#{Names.format(module)} already defines " <>
          Names.format_function({definition.name, definition.arity})
      end
    end)
  end

  defp signatures(%{function: function, name: name}) do
    for {_, arity} <- Function.signatures(function), do: {String.to_atom(name), arity}
  end
end
