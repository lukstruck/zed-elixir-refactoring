defmodule ElixirRefactor.FunctionCode do
  @moduledoc """
  Finds the lines that make up a function: its clauses, specs, and the docs, attributes and
  comments directly above them.
  """

  alias ElixirRefactor.Function
  alias ElixirRefactor.Index.Facts
  alias ElixirRefactor.Index.ModuleDefinition
  alias ElixirRefactor.Lines
  alias ElixirRefactor.Syntax

  # Attributes and macros that describe the function below them.
  @attributes [:doc, :impl, :deprecated, :since]
  @macros [:attr, :slot]

  @doc """
  Returns the line ranges of a function in source order.

  Fails if the function cannot be cut out by line, with the line that is in the way.
  """
  @spec locate(String.t(), Facts.t(), ModuleDefinition.t(), Function.t()) ::
          {:ok, [Lines.range()]} | {:error, line :: pos_integer()}
  def locate(text, facts, module, function) do
    lines = Lines.split(text)
    clauses = clause_ranges(facts, module, function)
    forms = for form <- module.forms, range = Syntax.range(form), do: {form, range}
    {own, others} = forms |> own_forms(clauses, function) |> split_forms(forms)

    ranges = Enum.map(own, &with_comments(&1, lines))
    nested = clauses -- own

    case {nested, Enum.find(ranges, &shared?(&1, others, module))} do
      {[{{line, _}, _} | _], _} -> {:error, line}
      {[], {line, _}} -> {:error, line}
      {[], nil} -> {:ok, ranges}
    end
  end

  defp clause_ranges(facts, module, function) do
    {from, to} = module.range

    for d <- facts.definitions,
        d.path == module.path and d.module == module.name and d.range >= {from, from} and
          d.range <= {to, to},
        {d.name, d.arity} == {function.name, function.arity},
        do: d.range
  end

  # Collects the attributes above a clause until it is clear whose they are.
  defp own_forms(forms, clauses, function) do
    {own, _pending} =
      Enum.reduce(forms, {[], []}, fn {form, range}, {own, pending} ->
        cond do
          range in clauses -> {[range | pending] ++ own, []}
          spec_of?(form, function) -> {[range | own], pending}
          describes_next?(form) -> {own, [range | pending]}
          match?({:@, _, [{:spec, _, _}]}, form) -> {own, pending}
          true -> {own, []}
        end
      end)

    own
  end

  defp split_forms(own, forms) do
    ranges = Enum.map(forms, &elem(&1, 1))
    {Enum.filter(ranges, &(&1 in own)), Enum.reject(ranges, &(&1 in own))}
  end

  defp spec_of?({:@, _, [{:spec, _, [spec]}]}, function) do
    signature =
      case spec do
        {:when, _, [signature, _]} -> signature
        signature -> signature
      end

    case signature do
      {:"::", _, [{name, _, args}, _]} ->
        Function.covers?(function, name, if(is_list(args), do: length(args), else: 0))

      _ ->
        false
    end
  end

  defp spec_of?(_form, _function), do: false

  defp describes_next?({:@, _, [{name, _, _}]}), do: name in @attributes
  defp describes_next?({name, _, args}), do: name in @macros and is_list(args)
  defp describes_next?(_form), do: false

  defp with_comments({{first, _}, {last, _}}, lines) do
    above =
      (first - 1)..1//-1
      |> Enum.take_while(&(Lines.at(lines, &1) =~ ~r/^\s*#/))
      |> length()

    {first - above, last}
  end

  defp shared?({first, last}, others, module) do
    {{module_first, _}, {module_last, _}} = module.body || module.range

    first <= module_first or last >= module_last or
      Enum.any?(others, fn {{from, _}, {to, _}} -> from <= last and to >= first end)
  end
end
