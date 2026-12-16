defmodule ElixirRefactor.CallEditsTest do
  use ExUnit.Case, async: true

  alias ElixirRefactor.CallEdits
  alias ElixirRefactor.Edit
  alias ElixirRefactor.Project

  defp change(text, fun) do
    calls = for call <- Project.new(%{"a.ex" => text}).index.calls, call.name == :f, do: call
    Edit.apply_all(text, Enum.flat_map(calls, fun))
  end

  test "to_local" do
    assert change("x |> A.f() |> A.B.f |> g(&A.f/1, A.f)", &CallEdits.to_local/1) ==
             "x |> f() |> f() |> g(&f/1, f())"

    assert change("apply(A, :f, [])", &CallEdits.to_local/1) == "apply(__MODULE__, :f, [])"
    assert change("f(1)", &CallEdits.to_local/1) == "f(1)"
  end

  test "to_remote" do
    assert change("x |> f |> f(1) |> g(&f/1)", &CallEdits.to_remote(&1, "B")) ==
             "x |> B.f() |> B.f(1) |> g(&B.f/1)"

    assert change("{A.f, {A, :f, []}}", &CallEdits.to_remote(&1, "B.C")) ==
             "{B.C.f, {B.C, :f, []}}"
  end
end
