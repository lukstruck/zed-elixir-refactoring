defmodule ElixirRefactor.CallEdits do
  @moduledoc "Changes which module a call names."

  alias ElixirRefactor.Edit
  alias ElixirRefactor.Index.Call

  @doc "Makes a remote call local."
  @spec to_local(Call.t()) :: [Edit.t()]
  def to_local(%{ref: nil}), do: []

  def to_local(%{form: form, ref: ref}) when form in [:mfa, :delegate],
    do: [Edit.new(ref.range, "__MODULE__")]

  def to_local(%{ref: %{range: {from, _}}, name_range: {to, _}} = call),
    do: [Edit.new({from, to}, "") | parentheses(call)]

  @doc "Makes a call go to the module with the given name."
  @spec to_remote(Call.t(), String.t()) :: [Edit.t()]
  def to_remote(%{ref: nil, name_range: {from, _}} = call, name),
    do: [Edit.insert(from, name <> ".") | parentheses(call)]

  def to_remote(%{ref: ref}, name), do: [Edit.new(ref.range, name)]

  # Without them, a local call would be a variable.
  defp parentheses(%{bare: true, name_range: {_, to}}), do: [Edit.insert(to, "()")]
  defp parentheses(_call), do: []
end
