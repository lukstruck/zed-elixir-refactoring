defmodule ElixirRefactor.MixProject do
  use Mix.Project

  def project do
    [
      app: :elixir_refactor,
      version: "0.1.0",
      elixir: "~> 1.19",
      start_permanent: Mix.env() == :prod,
      elixirc_paths: if(Mix.env() == :test, do: ["lib", "test/support"], else: ["lib"]),
      description: "Cross-module refactorings for Elixir projects",
      package: [licenses: ["Apache-2.0"], links: %{}],
      escript: escript(),
      deps: deps()
    ]
  end

  # Without -noinput the VM would read the keys meant for fzf.
  defp escript do
    [main_module: ElixirRefactor.CLI.Main, name: "elixir-refactor", emu_args: "-noinput"]
  end

  # Run "mix help compile.app" to learn about applications.
  def application do
    [
      extra_applications: [:logger]
    ]
  end

  # Run "mix help deps" to learn about dependencies.
  defp deps do
    [
      {:sourceror, "~> 1.13"}
    ]
  end
end
