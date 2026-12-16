defmodule ElixirRefactor.MoveFunction.DocsTest do
  use ElixirRefactor.RefactorCase, async: true

  alias ElixirRefactor.MoveFunction

  test "docs name the right modules" do
    assert_refactored(
      %{
        "lib/source.ex" => """
        defmodule App.Source do
          @moduledoc "Has `go/1` and `stay/1`."

          @doc \"\"\"
          Unlike `stay/1`, or `go/1` itself.

              iex> App.Source.go(1)
          \"\"\"
          def go(x), do: x
          def stay(x), do: x
        end
        """,
        "lib/target.ex" => "defmodule App.Target do\nend\n",
        "lib/caller.ex" => """
        defmodule Caller do
          @moduledoc "See `App.Source.go/1` and `go/1`."
        end
        """
      },
      &MoveFunction.run(&1, "App.Source", "go/1", "App.Target"),
      %{
        "lib/source.ex" => """
        defmodule App.Source do
          @moduledoc "Has `App.Target.go/1` and `stay/1`."

          def stay(x), do: x
        end
        """,
        "lib/target.ex" => """
        defmodule App.Target do
          @doc \"\"\"
          Unlike `App.Source.stay/1`, or `go/1` itself.

              iex> App.Target.go(1)
          \"\"\"
          def go(x), do: x
        end
        """,
        "lib/caller.ex" => """
        defmodule Caller do
          @moduledoc "See `App.Target.go/1` and `go/1`."
        end
        """
      }
    )
  end
end
