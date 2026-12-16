defmodule ElixirRefactor.Placement do
  @moduledoc "Decides where new code goes in a module."

  alias ElixirRefactor.Draft
  alias ElixirRefactor.Edit
  alias ElixirRefactor.Function
  alias ElixirRefactor.FunctionCode
  alias ElixirRefactor.Index.ModuleDefinition
  alias ElixirRefactor.Lines
  alias ElixirRefactor.Names
  alias ElixirRefactor.Syntax

  @public [:def, :defmacro, :defguard, :defdelegate]
  @private [:defp, :defmacrop, :defguardp]

  @typedoc "`code` is for public functions, `helpers` for private ones."
  @type content :: %{directives: [String.t()], code: String.t(), helpers: String.t()}

  @doc "Returns the text of a new module."
  @spec new_module([atom()], content()) :: String.t()
  def new_module(name, content),
    do: "defmodule #{Names.format(name)} do\n#{body(content, "  ")}end\n"

  @doc "Adds code, already indented, to a module."
  @spec insert(Draft.t(), ModuleDefinition.t(), content()) :: Draft.t()
  def insert(draft, %{body: {{first, _}, {last, _}}} = module, content) do
    lines = Lines.split(draft.project.files[module.path])

    if Enum.all?((first + 1)..(last - 1)//1, &Lines.blank?(Lines.at(lines, &1))) do
      text = body(content, indentation(lines, module))
      Draft.edit(draft, module.path, Edit.new({{first + 1, 1}, {last, 1}}, text))
    else
      draft
      |> insert_directives(module, content.directives, lines)
      |> insert_blocks(module, content, lines)
    end
  end

  @doc "Returns the indentation of the code in a module."
  @spec indentation(tuple(), ModuleDefinition.t()) :: String.t()
  def indentation(lines, %{forms: [], range: {{line, _}, _}}),
    do: (lines |> Lines.at(line) |> Lines.indentation()) <> "  "

  def indentation(lines, %{forms: [form | _]} = module) do
    case Syntax.range(form) do
      {{line, _}, _} -> lines |> Lines.at(line) |> Lines.indentation()
      nil -> indentation(lines, %{module | forms: []})
    end
  end

  defp body(content, indentation) do
    [directive_text(content.directives, indentation), content.code, content.helpers]
    |> Enum.reject(&(&1 == ""))
    |> Enum.map_join("\n", &(&1 <> "\n"))
  end

  defp directive_text(directives, indentation),
    do: Enum.map_join(directives, "\n", &(indentation <> &1))

  defp insert_directives(draft, _module, [], _lines), do: draft

  defp insert_directives(draft, module, directives, lines) do
    case last_directive(draft.project.index, module) do
      nil ->
        text = directive_text(directives, indentation(lines, module))
        {line, before?} = directive_line(module)
        text = if before?, do: "#{text}\n\n", else: "\n#{text}\n"
        Draft.edit(draft, module.path, Edit.insert({line, 1}, text))

      directive ->
        Enum.reduce(directives, draft, &Draft.change(&2, directive, {:add, &1}))
    end
  end

  defp last_directive(index, module) do
    index.directives
    |> Enum.filter(&(&1.scope.path == module.path and &1.node in module.forms))
    |> List.last()
  end

  # Without other directives, they go below the docs of the module, or before everything else.
  defp directive_line(%{body: {{first, _}, _}} = module) do
    case Enum.find(module.forms, &match?({:@, _, [{:moduledoc, _, _}]}, &1)) do
      nil -> {first + 1, true}
      form -> {last_line(form) + 1, false}
    end
  end

  defp insert_blocks(draft, module, content, lines) do
    definitions = definitions(draft.project.index, module)
    public = definitions |> Enum.filter(&(&1.kind in @public)) |> List.last()
    private = Enum.find(definitions, &(&1.kind in @private))
    bottom = module.forms |> List.last() |> last_line()

    {code, helpers} =
      cond do
        public -> {{:after, elem(elem(public.range, 1), 0)}, {:after, bottom}}
        private -> {{:before, first_line(draft.project, module, private)}, {:after, bottom}}
        true -> {{:after, bottom}, {:after, bottom}}
      end

    draft
    |> insert_block(module, code, content.code, lines)
    |> insert_block(module, helpers, content.helpers, lines)
  end

  defp definitions(index, %{range: {from, to}} = module) do
    Enum.filter(index.definitions, fn definition ->
      {first, last} = definition.range

      definition.module == module.name and definition.path == module.path and first >= from and
        last <= to
    end)
  end

  defp first_line(project, module, definition) do
    function = Function.find(project.index, module.name, definition.name, definition.arity)

    case FunctionCode.locate(project.files[module.path], project.index, module, function) do
      {:ok, [{first, _} | _]} -> first
      {:error, _} -> definition.range |> elem(0) |> elem(0)
    end
  end

  defp last_line(form), do: form |> Syntax.range() |> elem(1) |> elem(0)

  defp insert_block(draft, _module, _place, "", _lines), do: draft

  defp insert_block(draft, module, {:before, line}, text, _lines),
    do: Draft.edit(draft, module.path, Edit.insert({line, 1}, text <> "\n\n"))

  defp insert_block(draft, module, {:after, line}, text, lines) do
    next = Lines.at(lines, line + 1)
    gap = if Lines.blank?(next) or next =~ ~r/^\s*end\b/, do: "", else: "\n"
    Draft.edit(draft, module.path, Edit.insert({line + 1, 1}, "\n#{text}\n#{gap}"))
  end
end
