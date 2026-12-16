defmodule ElixirRefactor.MoveFunction.ImportsTest do
  use ElixirRefactor.RefactorCase, async: true

  alias ElixirRefactor.MoveFunction

  defp aliased(caller_before, caller_after) do
    assert_refactored(
      %{
        "lib/source.ex" =>
          "defmodule App.Source do\n  def go(x), do: x\n  def stay(x), do: x\nend\n",
        "lib/target.ex" => "defmodule App.Target do\nend\n",
        "lib/other.ex" => "defmodule App.Other do\n  def go(x), do: x\nend\n",
        "lib/caller.ex" => caller_before
      },
      &MoveFunction.run(&1, "App.Source", "go/1", "App.Target"),
      %{
        "lib/source.ex" => "defmodule App.Source do\n  def stay(x), do: x\nend\n",
        "lib/target.ex" => "defmodule App.Target do\n  def go(x), do: x\nend\n",
        "lib/caller.ex" => caller_after
      }
    )
  end

  test "that import the function import it from the target" do
    aliased(
      """
      defmodule Caller do
        import App.Source, only: [go: 1, stay: 1]

        def a, do: go(stay(1))
      end

      defmodule Caller2 do
        import App.Source, only: [go: 1]
        def a, do: Enum.map([], &go/1)
      end

      defmodule Caller3 do
        import App.Source
        def a, do: go(stay(1))
      end

      defmodule Caller4 do
        import App.Source
        def a, do: go(1)
      end

      defmodule Caller5 do
        import App.Source, except: [go: 1]
        def a, do: stay(1)
      end
      """,
      """
      defmodule Caller do
        import App.Source, only: [stay: 1]
        import App.Target, only: [go: 1]

        def a, do: go(stay(1))
      end

      defmodule Caller2 do
        import App.Target, only: [go: 1]
        def a, do: Enum.map([], &go/1)
      end

      defmodule Caller3 do
        import App.Source
        import App.Target, only: [go: 1]
        def a, do: go(stay(1))
      end

      defmodule Caller4 do
        import App.Target, only: [go: 1]
        def a, do: go(1)
      end

      defmodule Caller5 do
        import App.Source
        def a, do: stay(1)
      end
      """
    )
  end

  test "that inherit the import through `use` keep working" do
    aliased(
      """
      defmodule Web do
        defmacro __using__(_) do
          quote do
            import App.Source
          end
        end
      end

      defmodule Caller do
        use Web
        def a, do: go(stay(1))
      end
      """,
      """
      defmodule Web do
        defmacro __using__(_) do
          quote do
            import App.Source
            import App.Target, only: [go: 1]
          end
        end
      end

      defmodule Caller do
        use Web
        def a, do: go(stay(1))
      end
      """
    )
  end

  test "are extended when the target is imported already" do
    aliased(
      """
      defmodule Caller do
        import App.Source, only: [go: 1]
        import App.Target, only: [old: 0]
        def a, do: go(old())
      end
      """,
      """
      defmodule Caller do
        import App.Target, only: [old: 0, go: 1]
        def a, do: go(old())
      end
      """
    )
  end
end
