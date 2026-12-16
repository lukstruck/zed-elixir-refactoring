defmodule ElixirRefactor.RenameFunctionTest do
  use ElixirRefactor.RefactorCase, async: true

  alias ElixirRefactor.RenameFunction

  defp rename(new, function \\ "go/1"), do: &RenameFunction.run(&1, "App.A", function, new)

  test "renames clauses, specs and local calls, but no other arity" do
    assert_refactored(
      %{
        "a.ex" => """
        defmodule App.A do
          @doc "See `go/1`, `App.A.go/1` and `go/2`."
          @spec go(term()) :: term()
          def go(nil), do: nil
          def go(x) when x > 1, do: go(x - 1)

          def go(x, go), do: {go, x |> go(), &go/1, &__MODULE__.go/1, go(1, 2)}
        end
        """
      },
      rename("run"),
      %{
        "a.ex" => """
        defmodule App.A do
          @doc "See `run/1`, `App.A.run/1` and `go/2`."
          @spec run(term()) :: term()
          def run(nil), do: nil
          def run(x) when x > 1, do: run(x - 1)

          def go(x, go), do: {go, x |> run(), &run/1, &__MODULE__.run/1, go(1, 2)}
        end
        """
      }
    )
  end

  test "renames calls with any number of default arguments" do
    assert_refactored(
      %{
        "a.ex" =>
          "defmodule App.A do\n  def go(x, y \\\\ 1), do: {x, y}\n  def f, do: go(1) + go(1, 2)\nend\n"
      },
      rename("run", "go/2"),
      %{
        "a.ex" =>
          "defmodule App.A do\n  def run(x, y \\\\ 1), do: {x, y}\n  def f, do: run(1) + run(1, 2)\nend\n"
      }
    )
  end

  test "renames calls, captures, tuples and imports elsewhere" do
    assert_refactored(
      %{
        "a.ex" => "defmodule App.A do\n  def go(x), do: x\n  def stay, do: 1\nend\n",
        "b.ex" => """
        defmodule B do
          alias App.A
          import App.A, only: [go: 1, stay: 0]

          def f(m), do: {A.go(1), &A.go/1, go(1), apply(A, :go, [1]), {A, :go, [1]}, m.go(1)}
        end
        """
      },
      rename("run!"),
      %{
        "a.ex" => "defmodule App.A do\n  def run!(x), do: x\n  def stay, do: 1\nend\n",
        "b.ex" => """
        defmodule B do
          alias App.A
          import App.A, only: [run!: 1, stay: 0]

          def f(m), do: {A.run!(1), &A.run!/1, run!(1), apply(A, :run!, [1]), {A, :run!, [1]}, m.go(1)}
        end
        """
      }
    )
    |> then(&assert [_] = &1.warnings)
  end

  test "keeps the names of delegates" do
    assert_refactored(
      %{
        "a.ex" => "defmodule App.A do\n  def go(x), do: x\nend\n",
        "b.ex" => """
        defmodule B do
          defdelegate go(x), to: App.A
          defdelegate other(x), to: App.A, as: :go
        end
        """
      },
      rename("run"),
      %{
        "a.ex" => "defmodule App.A do\n  def run(x), do: x\nend\n",
        "b.ex" => """
        defmodule B do
          defdelegate go(x), to: App.A, as: :run
          defdelegate other(x), to: App.A, as: :run
        end
        """
      }
    )
  end

  test "keeps what a renamed delegate calls" do
    assert_refactored(
      %{"a.ex" => "defmodule App.A do\n  defdelegate go(x), to: B\nend\n"},
      rename("run"),
      %{"a.ex" => "defmodule App.A do\n  defdelegate run(x), to: B, as: :go\nend\n"}
    )
  end

  test "refuses names that do not work" do
    a = %{
      "a.ex" =>
        "defmodule App.A do\n  def go(x), do: x\n  def run(x, y \\\\ 1), do: {x, y}\nend\n"
    }

    for {name, message} <- [
          {"go", "already has that name"},
          {"Go", "not a function name"},
          {"end", "not a function name"},
          {"run", "App.A already defines run/2"},
          {"hd", "hd/1 is part of Elixir's Kernel"}
        ],
        do: assert_refused(a, rename(name), message)

    b = "defmodule B do\n  import App.A\n  def fly(x), do: go(x)\nend\n"
    assert_refused(Map.put(a, "b.ex", b), rename("fly"), "B already defines fly/1")
  end

  test "refuses callbacks" do
    assert_refused(
      %{"a.ex" => "defmodule App.A do\n  @impl true\n  def go(x), do: x\nend\n"},
      rename("run"),
      "must keep its name, because it is a callback"
    )
  end
end
