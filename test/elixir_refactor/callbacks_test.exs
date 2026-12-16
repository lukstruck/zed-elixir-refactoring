defmodule ElixirRefactor.CallbacksTest do
  use ExUnit.Case, async: true

  alias ElixirRefactor.Callbacks
  alias ElixirRefactor.Function
  alias ElixirRefactor.Project

  defp reason(body, kind \\ "defmodule") do
    project = Project.new(%{"a.ex" => "#{kind} A do\n#{body}\nend\n"})
    {:ok, function} = Function.fetch(project, "A", "init/1")
    Callbacks.reason(project, function)
  end

  test "are marked with @impl" do
    assert reason("@impl true\n@doc false\ndef init(x), do: x") == "it is a callback"
    assert reason("@impl true\ndef other(x), do: x\ndef init(x), do: x") == nil
  end

  test "are declared with @callback" do
    assert reason("@callback init(term) :: term\ndef init(x), do: x") =~ "declared"
  end

  test "are known for behaviours of Elixir" do
    assert reason("use GenServer\ndef init(x), do: x") == "it is a callback of GenServer"
    assert reason("use Agent\ndef init(x), do: x") == nil
  end

  test "belong to a behaviour that the module names" do
    assert reason("@behaviour GenServer\ndef init(x), do: x") == "it is a callback of GenServer"

    own = "defmodule B do\n@callback init(term) :: term\nend\n@behaviour B\ndef init(x), do: x"
    assert reason(own) == "it is a callback of A.B"
  end

  test "are the functions of protocols" do
    assert reason("def init(x)", "defprotocol") == "it belongs to a protocol"
  end
end
