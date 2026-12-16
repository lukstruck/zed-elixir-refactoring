defmodule ElixirRefactor.TemplatesTest do
  use ExUnit.Case, async: true

  alias ElixirRefactor.Project
  alias ElixirRefactor.Templates

  test "finds whole words in templates only" do
    code = """
    defmodule A do
      def go(a), do: ~H"go"
      def b, do: ~H\"\"\"
      <%= go(1) %>
      <.gone />
      \"\"\"
    end
    """

    project = Project.new(%{"a.ex" => code})
    assert Templates.mentions(project, "a.ex", :go) == [2, 4]
    assert Templates.mentions(project, "a.ex", :nope) == []
    assert Templates.present?(project, "a.ex")
    refute Templates.present?(project, "b.ex")
  end

  test "finds words in template files" do
    project = Project.new(%{"a.heex" => "\n<.go />", "a.md" => "go"})
    assert Templates.mentions(project, "a.heex", :go) == [2]
    assert Templates.mentions(project, "a.md", :go) == []
  end
end
