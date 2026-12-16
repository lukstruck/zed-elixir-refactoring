defmodule ElixirRefactor.CLI.ProjectRoot do
  @moduledoc "Finds the Mix project a file belongs to."

  @doc "Returns the closest directory with a `mix.exs`, or the umbrella around it."
  @spec find(String.t(), (String.t() -> boolean())) :: {:ok, String.t()} | {:error, String.t()}
  def find(path, exists?) do
    path
    |> Path.dirname()
    |> Stream.iterate(&Path.dirname/1)
    |> Enum.reduce_while(nil, fn directory, _ ->
      cond do
        exists?.(Path.join(directory, "mix.exs")) ->
          {:halt, {:ok, umbrella(directory, exists?)}}

        directory == Path.dirname(directory) ->
          {:halt, {:error, "There is no mix.exs above #{path}"}}

        true ->
          {:cont, nil}
      end
    end)
  end

  defp umbrella(directory, exists?) do
    apps = Path.dirname(directory)
    umbrella = Path.dirname(apps)

    if Path.basename(apps) == "apps" and exists?.(Path.join(umbrella, "mix.exs")),
      do: umbrella,
      else: directory
  end
end
