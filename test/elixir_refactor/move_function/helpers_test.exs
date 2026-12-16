defmodule ElixirRefactor.MoveFunction.HelpersTest do
  use ElixirRefactor.RefactorCase, async: true

  alias ElixirRefactor.MoveFunction

  defp run(project),
    do: MoveFunction.run(project, "Source", "go/1", "Target", with_private: true)

  test "private functions move along, however deep" do
    assert_refactored(
      %{
        "lib/source.ex" => """
        defmodule Source do
          def go(x), do: one(x)

          # Counts.
          @spec one(integer()) :: integer()
          defp one(0), do: 0
          defp one(x), do: x |> two() |> one()

          def stay(x), do: x

          defp two(x), do: x - stay(1)
          defp three(x), do: x
        end
        """,
        "lib/target.ex" => """
        defmodule Target do
          def a, do: b()

          defp b, do: 1
        end
        """
      },
      &run/1,
      %{
        "lib/source.ex" => """
        defmodule Source do
          def stay(x), do: x

          defp three(x), do: x
        end
        """,
        "lib/target.ex" => """
        defmodule Target do
          def a, do: b()

          def go(x), do: one(x)

          defp b, do: 1

          # Counts.
          @spec one(integer()) :: integer()
          defp one(0), do: 0
          defp one(x), do: x |> two() |> one()

          defp two(x), do: x - Source.stay(1)
        end
        """
      }
    )
  end

  test "refuses helpers that other code uses" do
    source = """
    defmodule Source do
      def go(x), do: one(x)
      def stay(x), do: one(x)
      defp one(x), do: x
    end
    """

    assert_refused(
      %{"lib/source.ex" => source},
      &run/1,
      "the private function one/1 is also used by code that stays (lib/source.ex:3)"
    )

    source = """
    defmodule Source do
      def go(x), do: one(x)
      def stay(assigns), do: ~H"<.one />"
      defp one(x), do: x
    end
    """

    assert_refused(
      %{"lib/source.ex" => source},
      &run/1,
      "used by code that stays (lib/source.ex:3)"
    )
  end

  test "refuses helpers whose name is taken" do
    source = "defmodule Source do\n  def go(x), do: one(x)\n  defp one(x), do: x\nend\n"
    target = "defmodule Target do\n  defp one(x), do: x\nend\n"
    files = %{"lib/source.ex" => source, "lib/target.ex" => target}
    assert_refused(files, &run/1, "Target already defines one/1")
  end
end
