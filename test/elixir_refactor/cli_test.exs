defmodule ElixirRefactor.CLITest do
  use ExUnit.Case, async: true

  alias ElixirRefactor.CLI
  alias ElixirRefactor.FakeFiles
  alias ElixirRefactor.FakeTerminal

  setup do
    FakeFiles.put(%{"lib/a.ex" => "defmodule A do\nend\n"})
    :ok
  end

  defp run(line),
    do: line |> String.split() |> CLI.run(%{terminal: FakeTerminal, files: FakeFiles})

  test "shows the difference and writes it once confirmed" do
    FakeTerminal.answer(confirm?: true)
    assert run("rename-module lib/a.ex 1 --to B") == 0
    assert_received {:print, "--- lib/a.ex\n+++ lib/b.ex" <> _}
    assert_received {:confirm?, "Rename A to B?"}
    assert_received {:write, "/root", %{"lib/b.ex" => "defmodule B do\nend\n"}}
  end

  test "writes nothing if declined" do
    assert run("rename-module lib/a.ex 1 --to B") == 0
    refute_received {:write, _, _}
  end

  test "does not ask with --yes" do
    assert run("rename-module lib/a.ex 1 --to B --yes") == 0
    refute_received {:confirm?, _}
    assert_received {:write, _, _}
  end

  test "writes nothing if it cannot ask" do
    FakeTerminal.answer(interactive?: false)
    assert run("rename-module lib/a.ex 1 --to B") == 1
    assert_received {:print_error, "Nothing was changed. Use --yes" <> _}
    refute_received {:write, _, _}
  end

  test "shows warnings" do
    FakeFiles.put(%{"lib/a.ex" => "defmodule A do\nend\n", "lib/x.ex" => "A.f("})
    run("rename-module lib/a.ex 1 --to B")
    assert_received {:print, "\nPlease check:\n  - " <> _}
  end

  test "explains refusals" do
    assert run("move-function lib/a.ex 1 --to B") == 1
    assert_received {:print_error, "There is no function at lib/a.ex:1"}
  end

  test "explains the usage" do
    assert run("--help") == 0
    assert_received {:print, "Usage: " <> _}
    assert run("fly") == 2
    assert_received {:print_error, "Unknown command fly\n\nUsage: " <> _}
  end
end
