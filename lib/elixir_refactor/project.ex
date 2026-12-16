defmodule ElixirRefactor.Project do
  @moduledoc """
  The source files a refactoring works on, held in memory and indexed.

  Nothing here touches the file system; `files` maps paths to their text.
  """

  alias ElixirRefactor.Index

  defstruct files: %{}, invalid: %{}, index: nil

  @type t :: %__MODULE__{
          files: %{String.t() => String.t()},
          invalid: %{String.t() => String.t()},
          index: Index.Facts.t()
        }

  @spec new(%{String.t() => String.t()}) :: t()
  def new(files) do
    {asts, invalid} =
      files
      |> Enum.filter(fn {path, _} -> Path.extname(path) in [".ex", ".exs"] end)
      |> Enum.sort()
      |> Task.async_stream(fn {path, text} -> {path, parse(text)} end,
        ordered: true,
        timeout: :infinity
      )
      |> Enum.reduce({[], %{}}, fn
        {:ok, {path, {:ok, ast}}}, {asts, invalid} -> {[{path, ast} | asts], invalid}
        {:ok, {path, {:error, why}}}, {asts, invalid} -> {asts, Map.put(invalid, path, why)}
      end)

    %__MODULE__{files: files, invalid: invalid, index: Index.build(Enum.reverse(asts))}
  end

  defp parse(text) do
    with {:error, {meta, message, token}} <- Sourceror.parse_string(text),
         do: {:error, "line #{meta[:line]}: #{describe(message, token)}"}
  end

  defp describe({before, rest}, token), do: "#{before}#{token}#{rest}"
  defp describe(message, token), do: "#{message}#{token}"
end
