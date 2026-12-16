defmodule ElixirRefactor.Index.Rules.CallsTest do
  use ElixirRefactor.IndexCase, async: true

  defp calls(code), do: facts(code, [Rules.Calls, Rules.References], module: [:S]).calls
  defp picked(code), do: code |> calls() |> pick([:form, :module, :name, :arity])

  test "finds local and remote calls" do
    assert picked("f(1, g())") == [[:call, nil, :g, 0], [:call, nil, :f, 2]]
    assert picked("A.B.f(1)") == [[:call, [:A, :B], :f, 1]]
    assert picked("__MODULE__.f") == [[:call, [:S], :f, 0]]
    assert picked("variable") == []
  end

  test "counts the piped argument" do
    assert picked("x |> f() |> A.g(1) |> h") ==
             [[:call, nil, :f, 1], [:call, [:A], :g, 2], [:call, nil, :h, 1]]

    assert [%{bare: false}, %{bare: true}] = calls("x |> f() |> h")
  end

  test "knows where calls without parentheses are" do
    assert [%{range: {{1, 6}, {1, 7}}}] = calls("x |> f")
  end

  test "finds captures" do
    assert picked("{&f/1, &A.g/2, &h(&1, 1)}") ==
             [[:capture, nil, :f, 1], [:capture, [:A], :g, 2], [:call, nil, :h, 2]]
  end

  test "finds apply and MFA tuples" do
    assert picked("apply(A, :f, [1])") == [[:mfa, [:A], :f, 1]]
    assert picked("{A, :f, [1, 2]}") == [[:mfa, [:A], :f, 2]]
    assert picked("apply(mod, :f, [1])") == [[:mfa, :dynamic, :f, 1]]
    assert picked("{mod, :f, []}") == []
    assert picked("apply(A, :f, args)") == []
  end

  test "finds calls to modules that are only known at runtime" do
    assert picked("mod.f(1)") == [[:call, :dynamic, :f, 1]]
    assert picked("&mod.f/1") == [[:capture, :dynamic, :f, 1]]
    assert picked("map.f") == []
  end

  test "knows where names are" do
    assert [%{name_range: {{1, 5}, {1, 6}}, ref: %{range: {{1, 1}, {1, 4}}}}] = calls("A.B.f(1)")
    assert [%{name_range: {{1, 10}, {1, 12}}}] = calls("apply(A, :f, [1])")
    assert [%{name_range: {{1, 2}, {1, 3}}}] = calls("&f/1")
  end

  test "looks into calls on values" do
    assert picked("x.y.(f())") |> Enum.member?([:call, nil, :f, 0])
    assert picked("f().y") |> Enum.member?([:call, nil, :f, 0])
  end
end
