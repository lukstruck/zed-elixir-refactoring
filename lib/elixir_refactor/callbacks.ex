defmodule ElixirRefactor.Callbacks do
  @moduledoc "Finds out whether others rely on a function having its name and arity."

  alias ElixirRefactor.Function
  alias ElixirRefactor.FunctionCode
  alias ElixirRefactor.Index.Scope
  alias ElixirRefactor.Names
  alias ElixirRefactor.Project

  @doc "Returns why a function is a callback, or `nil` if it is not known to be one."
  @spec reason(Project.t(), Function.t()) :: String.t() | nil
  def reason(project, function) do
    modules = Enum.filter(project.index.modules, &(&1.name == function.module))

    cond do
      Enum.any?(modules, &(&1.kind != :defmodule)) ->
        "it belongs to a protocol"

      declared?(project, function.module, function) ->
        "it is declared with @callback"

      Enum.any?(modules, &impl?(project, &1, function)) ->
        "it is a callback"

      behaviour = used_behaviour(project, function) ->
        "it is a callback of #{inspect(behaviour)}"

      name = implemented(project, modules, function) ->
        "it is a callback of #{Names.format(name)}"

      true ->
        nil
    end
  end

  defp declared?(project, behaviour, function) do
    Enum.any?(project.index.types, fn type ->
      type.kind in [:callback, :macrocallback] and type.module == behaviour and
        Function.covers?(function, type.name, type.arity)
    end)
  end

  defp impl?(project, module, function) do
    case FunctionCode.locate(project.files[module.path], project.index, module, function) do
      {:ok, ranges} ->
        Enum.any?(project.index.attributes, fn %{range: {{line, _}, _}} = attribute ->
          attribute.name == :impl and attribute.scope.path == module.path and
            Enum.any?(ranges, fn {first, last} -> line in first..last end)
        end)

      {:error, _} ->
        false
    end
  end

  # With @behaviour, @impl is optional.
  defp implemented(project, modules, function) do
    Enum.find_value(modules, fn module ->
      Enum.find_value(module.forms, fn
        {:@, _, [{:behaviour, _, [node]}]} ->
          {name, _} = Scope.resolve(module.scope, node)
          if name && (declared?(project, name, function) or built_in?(name, function)), do: name

        _ ->
          nil
      end)
    end)
  end

  # `use GenServer` and the like, where @impl is optional.
  defp used_behaviour(project, function) do
    Enum.find_value(project.index.directives, fn directive ->
      if directive.kind == :use and directive.scope.module == function.module and
           is_list(directive.module) do
        if built_in?(directive.module, function), do: Module.concat(directive.module)
      end
    end)
  end

  defp built_in?(module, function) when is_list(module) do
    module = Module.concat(module)

    module in Application.spec(:elixir, :modules) and Code.ensure_loaded?(module) and
      function_exported?(module, :behaviour_info, 1) and
      Enum.any?(module.behaviour_info(:callbacks), fn {name, arity} ->
        Function.covers?(function, name, arity)
      end)
  end

  defp built_in?(_module, _function), do: false
end
