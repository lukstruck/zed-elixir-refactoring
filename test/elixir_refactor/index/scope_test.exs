defmodule ElixirRefactor.Index.ScopeTest do
  use ExUnit.Case, async: true

  alias ElixirRefactor.Index.Directive
  alias ElixirRefactor.Index.Scope

  defp resolve(scope, code), do: Scope.resolve(scope, Sourceror.parse_string!(code))
  defp define(scope, code), do: Scope.define(scope, Sourceror.parse_string!(code))

  @id {"a.ex", 1, 1}
  @aliased %Directive{id: @id, kind: :alias, module: [:A, :B], as: :C}

  test "resolves plain, absolute and Erlang modules" do
    assert resolve(%Scope{}, "A.B") == {[:A, :B], nil}
    assert resolve(%Scope{}, ":lists") == {:lists, nil}
    assert resolve(%Scope{}, ~S(:"Elixir.A.B")) == {[:A, :B], nil}
    assert resolve(%Scope{}, "variable") == {nil, nil}
    assert resolve(%Scope{}, "nil") == {nil, nil}
  end

  test "resolves through aliases and says which one" do
    scope = Scope.add(%Scope{}, @aliased)
    assert resolve(scope, "C") == {[:A, :B], @id}
    assert resolve(scope, "C.D") == {[:A, :B, :D], @id}
    assert resolve(scope, "Elixir.C") == {[:C], nil}
  end

  test "resolves __MODULE__" do
    scope = %Scope{module: [:A]}
    assert resolve(scope, "__MODULE__") == {[:A], nil}
    assert resolve(scope, "__MODULE__.B") == {[:A, :B], nil}
  end

  test "a require only adds an alias if it asks for one" do
    directive = %{@aliased | kind: :require}
    assert Scope.add(%Scope{}, directive).aliases == %{}
    assert %{C: _} = Scope.add(%Scope{}, %{directive | explicit_as: true}).aliases
  end

  test "nested modules are aliased for the code after them" do
    assert {[:A, :B, :C], scope} = define(%Scope{module: [:A]}, "B.C")
    assert resolve(scope, "B.C") == {[:A, :B, :C], nil}
    assert {[:B], %Scope{aliases: aliases}} = define(%Scope{}, "B")
    assert aliases == %{}
  end
end
