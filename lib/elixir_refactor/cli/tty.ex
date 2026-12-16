defmodule ElixirRefactor.CLI.TTY do
  @moduledoc """
  Talks to the user in a terminal, with fzf for choosing.

  Programs started by the VM have pipes for input and output, but inherit standard error. That is
  how they find the terminal.
  """

  @behaviour ElixirRefactor.CLI.Terminal

  alias ElixirRefactor.CLI.Fzf

  @no_terminal {:error, "There is no terminal to ask in. Say what you want with --to"}

  @impl true
  def pick(prompt, items),
    do: if(interactive?(), do: fzf(Fzf.pick(prompt), items), else: @no_terminal)

  @impl true
  def ask(prompt, initial),
    do: if(interactive?(), do: fzf(Fzf.ask(prompt, initial), []), else: @no_terminal)

  defp fzf(arguments, items) do
    path = Path.join(System.tmp_dir!(), "elixir-refactor-#{System.pid()}")
    File.write!(path, Enum.map_join(items, &"#{&1}\n"), [:exclusive])

    try do
      {output, status} =
        System.cmd(
          "sh",
          ["-c", ~s(input=$1; shift; exec fzf "$@" < "$input"), "sh", path | arguments],
          env: [{"FZF_DEFAULT_OPTS", nil}, {"FZF_DEFAULT_OPTS_FILE", nil}]
        )

      Fzf.answer(output, status)
    after
      File.rm(path)
    end
  end

  @impl true
  def confirm?(question) do
    interactive?() and
      (
        IO.write("\n#{question} [Y/n] ")
        script = ~S|read -r answer < "$(tty <&2)" && printf %s "x$answer"|

        case System.cmd("sh", ["-c", script]) do
          {"x" <> answer, 0} -> answer |> String.trim() |> String.downcase() |> yes?()
          _ -> false
        end
      )
  end

  defp yes?(answer), do: answer in ["", "y", "yes"]

  @impl true
  def print(text), do: IO.puts(text)

  @impl true
  def print_error(text), do: IO.puts(:stderr, text)

  @impl true
  def interactive?, do: match?({_, 0}, System.cmd("sh", ["-c", "test -t 2"]))

  @impl true
  def colours?, do: System.get_env("NO_COLOR", "") == "" and match?({:ok, _}, :io.columns())
end
