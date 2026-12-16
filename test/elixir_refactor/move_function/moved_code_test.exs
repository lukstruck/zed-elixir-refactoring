defmodule ElixirRefactor.MoveFunction.MovedCodeTest do
  use ElixirRefactor.RefactorCase, async: true

  alias ElixirRefactor.MoveFunction

  @empty_target "defmodule Target do\nend\n"

  defp move(function, target \\ "Target"),
    do: &MoveFunction.run(&1, "Source", function, target)

  test "includes every clause, @doc, @spec and attached comments" do
    assert_refactored(
      %{
        "lib/source.ex" => """
        defmodule Source do
          def before, do: :before

          # Counts down.
          @doc \"\"\"
          Says hi.

            * indented
          \"\"\"
          @spec count(integer()) :: :done
          def count(0), do: :done
          # the recursive case
          def count(n) when n > 0, do: count(n - 1)

          def later, do: :later
        end
        """,
        "lib/target.ex" => """
        defmodule Target do
          def existing, do: helper()

          defp helper, do: 1
        end
        """
      },
      move("count/1"),
      %{
        "lib/source.ex" => """
        defmodule Source do
          def before, do: :before

          def later, do: :later
        end
        """,
        "lib/target.ex" => """
        defmodule Target do
          def existing, do: helper()

          # Counts down.
          @doc \"\"\"
          Says hi.

            * indented
          \"\"\"
          @spec count(integer()) :: :done
          def count(0), do: :done
          # the recursive case
          def count(n) when n > 0, do: count(n - 1)

          defp helper, do: 1
        end
        """
      }
    )
  end

  test "is picked up from scattered clauses and specs" do
    assert_refactored(
      %{
        "lib/source.ex" => """
        defmodule Source do
          @spec go(atom()) :: atom()
          @spec other(atom()) :: atom()
          def other(x), do: x

          # ---- section ----

          def go(:a), do: :a
          def go(x), do: x
        end
        """,
        "lib/target.ex" => @empty_target
      },
      move("go/1"),
      %{
        "lib/source.ex" => """
        defmodule Source do
          @spec other(atom()) :: atom()
          def other(x), do: x

          # ---- section ----
        end
        """,
        "lib/target.ex" => """
        defmodule Target do
          @spec go(atom()) :: atom()

          def go(:a), do: :a
          def go(x), do: x
        end
        """
      }
    )
  end

  test "can create the target module next to the source" do
    assert_refactored(
      %{"lib/source.ex" => "defmodule Source do\n  def go(x), do: x\nend\n"},
      move("go/1", "Source.NewTarget"),
      %{
        "lib/source.ex" => "defmodule Source do\nend\n",
        "lib/source/new_target.ex" => """
        defmodule Source.NewTarget do
          def go(x), do: x
        end
        """
      }
    )
  end

  test "keeps all arities of a function with default arguments together" do
    for function <- ["go/1", "go/2"] do
      code = "  def go(a, b \\\\ 1)\n  def go(a, b), do: a + b\n"

      assert_refactored(
        %{
          "lib/source.ex" => "defmodule Source do\n#{code}end\n",
          "lib/target.ex" => @empty_target
        },
        move(function),
        %{
          "lib/source.ex" => "defmodule Source do\nend\n",
          "lib/target.ex" => "defmodule Target do\n#{code}end\n"
        }
      )
    end
  end

  test "still reaches what stays behind in the source module" do
    assert_refactored(
      %{
        "lib/source.ex" => """
        defmodule Source do
          defstruct [:n]
          @type t :: %__MODULE__{}

          @spec go(t()) :: t
          def go(%__MODULE__{n: 0} = s), do: s
          def go(%__MODULE__{} = s), do: s |> step |> __MODULE__.go() |> Source.go() |> f(&step/1)
          def go(s), do: [apply(Source, :go, [s]), {__MODULE__, :step, [s]}, quote(do: Source.go(1))]

          def step(s), do: %{s | n: s.n - 1}
        end
        """,
        "lib/target.ex" => @empty_target
      },
      move("go/1"),
      %{
        "lib/source.ex" => """
        defmodule Source do
          defstruct [:n]
          @type t :: %__MODULE__{}

          def step(s), do: %{s | n: s.n - 1}
        end
        """,
        "lib/target.ex" => """
        defmodule Target do
          @spec go(Source.t()) :: Source.t
          def go(%Source{n: 0} = s), do: s
          def go(%Source{} = s), do: s |> Source.step() |> __MODULE__.go() |> go() |> f(&Source.step/1)
          def go(s), do: [apply(__MODULE__, :go, [s]), {Source, :step, [s]}, quote(do: Target.go(1))]
        end
        """
      }
    )
  end

  test "calls the functions of the target without its name" do
    assert_refactored(
      %{
        "lib/source.ex" => """
        defmodule Source do
          alias Target, as: T
          import Target, only: [two: 1]

          @spec go(T.t()) :: term
          def go(%T{} = x), do: x |> T.one() |> two()
        end
        """,
        "lib/target.ex" => """
        defmodule Target do
          @type t :: %__MODULE__{}
          defstruct []
          def one(x), do: x
          def two(x), do: x
        end
        """
      },
      move("go/1"),
      %{
        "lib/source.ex" => """
        defmodule Source do
        end
        """,
        "lib/target.ex" => """
        defmodule Target do
          @type t :: %__MODULE__{}
          defstruct []
          def one(x), do: x
          def two(x), do: x

          @spec go(t()) :: term
          def go(%__MODULE__{} = x), do: x |> one() |> two()
        end
        """
      }
    )
  end

  test "takes the aliases, imports and requires it needs along" do
    assert_refactored(
      %{
        "lib/deps.ex" => """
        defmodule Deps.Three do
          def three(x), do: x
          def four(x), do: x
        end
        """,
        "lib/source.ex" => """
        defmodule Source do
          alias Deps.One
          alias Deps.Two, as: Zwei
          import Deps.Three, only: [three: 1, four: 1]
          import Unknown
          require Integer

          def go(x) when Integer.is_odd(x), do: x |> One.one() |> Zwei.two() |> three() |> what()
          def rest(x), do: One.one(four(x))
        end
        """,
        "lib/target.ex" => """
        defmodule Target do
          @moduledoc false
          alias Deps.One

          def existing(x), do: One.one(x)
        end
        """
      },
      move("go/1"),
      %{
        "lib/source.ex" => """
        defmodule Source do
          alias Deps.One
          import Deps.Three, only: [four: 1]
          import Unknown
          require Integer

          def rest(x), do: One.one(four(x))
        end
        """,
        "lib/target.ex" => """
        defmodule Target do
          @moduledoc false
          alias Deps.One
          alias Deps.Two, as: Zwei
          import Unknown
          import Deps.Three, only: [three: 1]
          require Integer

          def existing(x), do: One.one(x)

          def go(x) when Integer.is_odd(x), do: x |> One.one() |> Zwei.two() |> three() |> what()
        end
        """
      }
    )
  end

  test "spells out a module whose alias means something else in the target" do
    assert_refactored(
      %{
        "lib/source.ex" => """
        defmodule Source do
          alias A.Thing

          def go do
            alias Thing.Inner
            {Thing.f(), Inner.f(), Elixir.Thing.f()}
          end
        end
        """,
        "lib/target.ex" => """
        defmodule Target do
          alias B.Thing

          def b, do: Thing.f()
        end
        """
      },
      move("go/0"),
      %{
        "lib/source.ex" => "defmodule Source do\nend\n",
        "lib/target.ex" => """
        defmodule Target do
          alias B.Thing

          def b, do: Thing.f()

          def go do
            alias A.Thing.Inner
            {A.Thing.f(), Inner.f(), Elixir.Thing.f()}
          end
        end
        """
      }
    )
  end

  test "names the module of an import that would clash" do
    assert_refactored(
      %{
        "lib/lib.ex" => "defmodule Lib do\n  def f(x), do: x\nend\n",
        "lib/source.ex" => "defmodule Source do\n  import Lib\n\n  def go(x), do: x |> f\nend\n",
        "lib/target.ex" => "defmodule Target do\n  def f(x), do: x\nend\n"
      },
      move("go/1"),
      %{
        "lib/source.ex" => "defmodule Source do\nend\n",
        "lib/target.ex" => """
        defmodule Target do
          def f(x), do: x

          def go(x), do: x |> Lib.f()
        end
        """
      }
    )
  end

  test "warns about functions that `use` may have brought" do
    changeset =
      assert_refactored(
        %{
          "lib/source.ex" =>
            "defmodule Source do\n  use Magic\n  def go(x), do: {if(x, do: 1), trick(x)}\nend\n",
          "lib/target.ex" => @empty_target
        },
        move("go/1"),
        %{
          "lib/source.ex" => "defmodule Source do\n  use Magic\nend\n",
          "lib/target.ex" =>
            "defmodule Target do\n  def go(x), do: {if(x, do: 1), trick(x)}\nend\n"
        }
      )

    assert changeset.warnings == [
             "lib/source.ex:3: trick/1 may come from `use Magic`, which Target does not have"
           ]
  end
end
