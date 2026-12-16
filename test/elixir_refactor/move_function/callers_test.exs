defmodule ElixirRefactor.MoveFunction.CallersTest do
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

  test "in the source module call the target" do
    assert_refactored(
      %{
        "lib/source.ex" => """
        defmodule Source do
          def go(x), do: x

          def run(xs), do: {Enum.map(xs, &go/1), go(1), xs |> go(), __MODULE__.go(2)}
          def shadow(go), do: go
        end
        """,
        "lib/target.ex" => "defmodule Target do\nend\n"
      },
      &MoveFunction.run(&1, "Source", "go/1", "Target"),
      %{
        "lib/source.ex" => """
        defmodule Source do
          def run(xs), do: {Enum.map(xs, &Target.go/1), Target.go(1), xs |> Target.go(), Target.go(2)}
          def shadow(go), do: go
        end
        """,
        "lib/target.ex" => "defmodule Target do\n  def go(x), do: x\nend\n"
      }
    )
  end

  test "in the target module become local" do
    assert_refactored(
      %{
        "lib/source.ex" => """
        defmodule Source do
          def go(x), do: x
          def zero, do: 0
        end
        """,
        "lib/target.ex" => """
        defmodule Target do
          alias Source, as: S

          def a(xs), do: Enum.map(xs, &Source.go/1)
          def b(x), do: x |> S.go()
        end
        """
      },
      &MoveFunction.run(&1, "Source", "go/1", "Target"),
      %{
        "lib/source.ex" => "defmodule Source do\n  def zero, do: 0\nend\n",
        "lib/target.ex" => """
        defmodule Target do
          def a(xs), do: Enum.map(xs, &go/1)
          def b(x), do: x |> go()

          def go(x), do: x
        end
        """
      }
    )
  end

  test "only change for the moved name and arity" do
    assert_refactored(
      %{
        "lib/source.ex" => """
        defmodule Source do
          def go(x), do: x
          def go(x, y), do: x + y
        end
        """,
        "lib/target.ex" => "defmodule Target do\nend\n",
        "lib/caller.ex" => """
        defmodule Caller do
          def a, do: Source.go(1) + Source.go(1, 2)
          def b, do: 1 |> Source.go(2)
          def c, do: {&Source.go/1, &Source.go/2, &Source.go(&1, 3)}
        end
        """
      },
      &MoveFunction.run(&1, "Source", "go/1", "Target"),
      %{
        "lib/source.ex" => "defmodule Source do\n  def go(x, y), do: x + y\nend\n",
        "lib/target.ex" => "defmodule Target do\n  def go(x), do: x\nend\n",
        "lib/caller.ex" => """
        defmodule Caller do
          def a, do: Target.go(1) + Source.go(1, 2)
          def b, do: 1 |> Source.go(2)
          def c, do: {&Target.go/1, &Source.go/2, &Source.go(&1, 3)}
        end
        """
      }
    )
  end

  test "swap an alias that is no longer used" do
    aliased(
      """
      defmodule Caller do
        alias App.Source

        def a, do: Source.go(1)
      end
      """,
      """
      defmodule Caller do
        alias App.Target

        def a, do: Target.go(1)
      end
      """
    )
  end

  test "gain an alias when the old one is still used" do
    aliased(
      """
      defmodule Caller do
        alias App.Source

        def a, do: Source.go(1)
        def b, do: Source.stay(1)
      end
      """,
      """
      defmodule Caller do
        alias App.Source
        alias App.Target

        def a, do: Target.go(1)
        def b, do: Source.stay(1)
      end
      """
    )
  end

  test "reuse an existing alias, even through a prefix" do
    aliased(
      """
      defmodule Caller do
        alias App.Source
        alias App.Target, as: T

        def a, do: Source.go(1)
        def b, do: T
      end
      """,
      """
      defmodule Caller do
        alias App.Target, as: T

        def a, do: T.go(1)
        def b, do: T
      end
      """
    )
  end

  test "work with multi-aliases" do
    aliased(
      """
      defmodule Caller do
        alias App.{Other, Source}

        def a, do: Source.go(Other.go(1))
      end
      """,
      """
      defmodule Caller do
        alias App.{Other, Target}

        def a, do: Target.go(Other.go(1))
      end
      """
    )
  end

  test "use the full name when the alias would clash" do
    aliased(
      """
      defmodule Caller do
        alias App.Source
        alias App.Other, as: Target

        def a, do: Source.go(Target.go(1))
      end
      """,
      """
      defmodule Caller do
        alias App.Other, as: Target

        def a, do: App.Target.go(Target.go(1))
      end
      """
    )
  end

  test "include defdelegate, apply, MFA tuples and nested aliases" do
    aliased(
      """
      defmodule Caller do
          defdelegate go(x), to: App.Source

        def a, do: apply(App.Source, :go, [1])
        def b, do: {App.Source, :go, [1]}
        def c do
          alias App.Source, as: S
          S.go(1)
        end
      end
      """,
      """
      defmodule Caller do
          defdelegate go(x), to: App.Target

        def a, do: apply(App.Target, :go, [1])
        def b, do: {App.Target, :go, [1]}
        def c do
          alias App.Target
          Target.go(1)
        end
      end
      """
    )
  end

  test "in quoted code change, unless they go to the module it ends up in" do
    assert_refactored(
      %{
        "lib/source.ex" => """
        defmodule Source do
          def go(x), do: x

          defmacro mac(x) do
            quote do
              {go(1), unquote(go(x)), unquote(__MODULE__).go(2), Source.go(3), __MODULE__.go(4)}
            end
          end
        end
        """,
        "lib/target.ex" => "defmodule Target do\nend\n"
      },
      &MoveFunction.run(&1, "Source", "go/1", "Target"),
      %{
        "lib/source.ex" => """
        defmodule Source do
          defmacro mac(x) do
            quote do
              {go(1), unquote(Target.go(x)), unquote(Target).go(2), Target.go(3), __MODULE__.go(4)}
            end
          end
        end
        """,
        "lib/target.ex" => "defmodule Target do\n  def go(x), do: x\nend\n"
      }
    )
  end
end
