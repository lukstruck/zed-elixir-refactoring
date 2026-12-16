defmodule ElixirRefactor.Index.Rules.Texts do
  @moduledoc "Strings and sigils. Code in interpolations is visited as usual."
  @behaviour ElixirRefactor.Index.Rule

  alias ElixirRefactor.Index.Facts
  alias ElixirRefactor.Index.Rule
  alias ElixirRefactor.Index.Text
  alias ElixirRefactor.Syntax

  @heredocs ["\"\"\"", "'''"]

  @impl true
  def visit({:__block__, meta, [text]} = node, scope, facts, _walk) when is_binary(text),
    do: {scope, add_multiline(facts, node, meta, scope)}

  def visit({:<<>>, meta, parts} = node, scope, facts, walk),
    do: {scope, parts |> Rule.isolated(scope, facts, walk) |> add_multiline(node, meta, scope)}

  def visit({sigil, meta, [{:<<>>, _, parts}, modifiers]} = node, scope, facts, walk)
      when is_atom(sigil) and is_list(modifiers) do
    if String.starts_with?(to_string(sigil), "sigil_") and meta[:delimiter] do
      facts = Rule.isolated(parts, scope, facts, walk)
      facts = if sigil == :sigil_H, do: add(facts, :template, node, scope), else: facts
      {scope, add_multiline(facts, node, meta, scope)}
    else
      :skip
    end
  end

  def visit(_node, _scope, _facts, _walk), do: :skip

  defp add_multiline(facts, node, meta, scope) do
    with delimiter when delimiter not in [nil | @heredocs] <- meta[:delimiter],
         {{first, _}, {last, _}} when last > first <- Syntax.range(node) do
      add(facts, :multiline, node, scope)
    else
      _ -> facts
    end
  end

  defp add(facts, kind, node, scope),
    do: Facts.add(facts, :texts, %Text{kind: kind, range: Syntax.range(node), scope: scope})
end
