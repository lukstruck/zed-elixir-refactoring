defmodule ElixirRefactor.HideFunctionTest do
  use ElixirRefactor.RefactorCase, async: true

  alias ElixirRefactor.HideFunction

  defp hide, do: &HideFunction.run(&1, "App.A", "go/1")

  test "makes all clauses private and the documentation a comment" do
    changeset =
      assert_refactored(
        %{
          "a.ex" => """
          defmodule App.A do
            def f, do: {go(1), &go/1}

            @doc \"\"\"
            Goes.

                iex> go(1)
            \"\"\"
            @spec go(term()) :: term()
            def go(nil), do: nil
            def go(x), do: x
            def go(x, y), do: {x, y}
          end
          """
        },
        hide(),
        %{
          "a.ex" => """
          defmodule App.A do
            def f, do: {go(1), &go/1}

            # Goes.
            #
            #     iex> go(1)
            @spec go(term()) :: term()
            defp go(nil), do: nil
            defp go(x), do: x
            def go(x, y), do: {x, y}
          end
          """
        }
      )

    assert changeset.warnings == []
  end

  test "removes @doc false" do
    assert_refactored(
      %{
        "a.ex" =>
          "defmodule App.A do\n  def f, do: go(1)\n\n  @doc false\n  def go(x), do: x\nend\n"
      },
      hide(),
      %{"a.ex" => "defmodule App.A do\n  def f, do: go(1)\n\n  defp go(x), do: x\nend\n"}
    )
  end

  test "warns if nothing uses the function" do
    changeset =
      assert_refactored(
        %{"a.ex" => "defmodule App.A do\n  def go(x), do: go(x)\nend\n"},
        hide(),
        %{"a.ex" => "defmodule App.A do\n  defp go(x), do: go(x)\nend\n"}
      )

    assert ["Nothing uses go/1 once it is private"] = changeset.warnings
  end

  @a "defmodule App.A do\n  def go(x), do: x\nend\n"

  test "refuses when other modules use the function" do
    for use <- ["App.A.go(1)", "&App.A.go/1", "{App.A, :go, [1]}"] do
      assert_refused(
        %{"a.ex" => @a, "b.ex" => "defmodule B do\n  def f, do: #{use}\nend\n"},
        hide(),
        "go/1 is used in b.ex:2"
      )
    end

    assert_refused(
      %{"a.ex" => @a, "b.ex" => "defmodule B do\n  import App.A, only: [go: 1]\nend\n"},
      hide(),
      "go/1 is used in b.ex:2"
    )

    assert_refused(
      %{"a.ex" => @a, "b.ex" => "defmodule B do\n  import App.A\n  def f, do: go(1)\nend\n"},
      hide(),
      "go/1 is used in b.ex:3"
    )
  end

  test "refuses calls that name the own module" do
    assert_refused(
      %{"a.ex" => "defmodule App.A do\n  def go(x), do: __MODULE__.go(x)\nend\n"},
      hide(),
      "go/1 is used in a.ex:2"
    )
  end

  test "refuses use in quoted code" do
    assert_refused(
      %{
        "a.ex" => """
        defmodule App.A do
          defmacro m, do: quote(do: go(1))
          def go(x), do: x
        end
        """
      },
      hide(),
      "go/1 is used in a.ex:2"
    )
  end

  test "refuses private functions, macros and callbacks" do
    for {definition, reason} <- [
          {"defp go(x), do: x", "already private"},
          {"defmacro go(x), do: x", "a macro"},
          {"@impl true\n  def go(x), do: x", "it is a callback"}
        ] do
      assert_refused(
        %{"a.ex" => "defmodule App.A do\n  #{definition}\nend\n"},
        hide(),
        reason
      )
    end
  end
end
