defmodule ElixirRefactor.CLI.Commands.MoveFunction do
  @moduledoc "Moves the function at the cursor to a module the user picks."

  @behaviour ElixirRefactor.CLI.Command

  alias ElixirRefactor.Cursor
  alias ElixirRefactor.Function
  alias ElixirRefactor.MoveFunction
  alias ElixirRefactor.Names

  @impl true
  def name, do: "move-function"

  @impl true
  def summary, do: "Move a public function to another module and update its callers"

  @impl true
  def switches, do: [to: :string, with_private: :boolean]

  @impl true
  def run(%{project: project, options: options} = context) do
    with {:ok, function} <- Cursor.function_at(project, context.path, context.line),
         {:ok, target} <- target(context, function) do
      source = Names.format(function.module)
      move = &MoveFunction.run(project, source, Function.format(function), target, &1)

      if options[:with_private],
        do: move.(with_private: true),
        else: offer_helpers(move.([]), move, context.terminal)
    end
  end

  defp target(%{options: options, terminal: terminal, project: project}, function) do
    case options[:to] do
      nil ->
        terminal.pick("Move #{Function.format(function)} to", modules(project, function.module))

      target ->
        {:ok, target}
    end
  end

  # The modules closest to the source come first.
  defp modules(project, source) do
    for(
      %{kind: :defmodule, name: name} <- project.index.modules,
      is_list(name) and name != source,
      uniq: true,
      do: name
    )
    |> Enum.sort_by(&{-common(&1, source), &1})
    |> Enum.map(&Names.format/1)
  end

  defp common([same | a], [same | b]), do: 1 + common(a, b)
  defp common(_, _), do: 0

  defp offer_helpers({:ok, changeset}, _move, _terminal), do: {:ok, changeset}

  defp offer_helpers({:error, message}, move, terminal) do
    case move.(with_private: true) do
      {:ok, changeset} ->
        if terminal.confirm?(message <> "\n\nMove the private functions along?"),
          do: {:ok, changeset},
          else: {:error, message <> "\n\nUse --with-private to move them along."}

      {:error, _} ->
        {:error, message}
    end
  end
end
