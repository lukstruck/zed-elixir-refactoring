defmodule ElixirRefactor.CLI.SourceFiles do
  @moduledoc "Decides which files of a project a refactoring looks at."

  @extensions ~w(.ex .exs .heex .eex .leex)
  @skipped ~w(deps _build node_modules)

  @spec source?(String.t()) :: boolean()
  def source?(name), do: Path.extname(name) in @extensions and not hidden?(name)

  @spec enter?(String.t()) :: boolean()
  def enter?(name), do: name not in @skipped and not hidden?(name)

  defp hidden?(name), do: String.starts_with?(name, ".")
end
