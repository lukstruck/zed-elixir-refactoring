defmodule ElixirRefactor.Draft do
  @moduledoc """
  Collects the parts of a refactoring, which may depend on and touch each other, until they can
  be turned into a changeset.
  """

  alias ElixirRefactor.Changeset
  alias ElixirRefactor.DirectiveEdits
  alias ElixirRefactor.Edit
  alias ElixirRefactor.Index.Directive
  alias ElixirRefactor.Index.ModuleRef
  alias ElixirRefactor.Lines
  alias ElixirRefactor.Project

  @enforce_keys [:project]
  defstruct [
    :project,
    edits: [],
    changes: [],
    removed: [],
    released: MapSet.new(),
    creates: %{},
    renames: %{},
    warnings: []
  ]

  @type t :: %__MODULE__{}

  @spec new(Project.t()) :: t()
  def new(project), do: %__MODULE__{project: project}

  @spec edit(t(), String.t(), Edit.t()) :: t()
  def edit(draft, path, edit), do: %{draft | edits: [{path, edit} | draft.edits]}

  @doc "Changes a directive, as described in `ElixirRefactor.DirectiveEdits`."
  @spec change(t(), Directive.t(), DirectiveEdits.change()) :: t()
  def change(draft, directive, change),
    do: %{draft | changes: [{directive, change} | draft.changes]}

  @doc "Removes a directive, which releases the module names in it."
  @spec drop(t(), Directive.t()) :: t()
  def drop(draft, directive) do
    draft.project.index.module_refs
    |> Enum.filter(&(&1.role in [{:directive, directive.id}, {:entry, directive.id}]))
    |> Enum.reduce(draft, &release(&2, &1))
    |> change(directive, :drop)
  end

  @spec remove_lines(t(), String.t(), [Lines.range()]) :: t()
  def remove_lines(draft, path, ranges),
    do: %{draft | removed: Enum.map(ranges, &{path, &1}) ++ draft.removed}

  @spec create(t(), String.t(), String.t()) :: t()
  def create(draft, path, text), do: put_in(draft.creates[path], text)

  @spec rename(t(), String.t(), String.t()) :: t()
  def rename(draft, from, to), do: put_in(draft.renames[from], to)

  @doc "Warns about a line."
  @spec warn(t(), String.t(), pos_integer(), String.t()) :: t()
  def warn(draft, path, line, message), do: warn(draft, "#{path}:#{line}: #{message}")

  @spec warn(t(), String.t()) :: t()
  def warn(draft, message), do: %{draft | warnings: [message | draft.warnings]}

  @doc "Notes that a module name will no longer be in the code."
  @spec release(t(), ModuleRef.t()) :: t()
  def release(draft, ref), do: update_in(draft.released, &MapSet.put(&1, key(ref)))

  @spec released?(t(), ModuleRef.t()) :: boolean()
  def released?(draft, ref), do: key(ref) in draft.released

  defp key(ref), do: {ref.scope.path, ref.range}

  @spec to_changeset(t(), String.t()) :: Changeset.t()
  def to_changeset(draft, title) do
    edits = group(draft.edits)
    changes = draft.changes |> Enum.map(fn {d, c} -> {d.scope.path, {d, c}} end) |> group()
    removed = group(draft.removed)
    paths = [edits, changes, removed] |> Enum.flat_map(&Map.keys/1) |> Enum.uniq()

    %Changeset{
      title: title,
      creates: draft.creates,
      renames: draft.renames,
      warnings: draft.warnings |> Enum.reverse() |> Enum.uniq(),
      edits:
        Map.new(paths, fn path ->
          text = draft.project.files[path]
          {directive_edits, lines} = DirectiveEdits.build(text, Map.get(changes, path, []))
          line_edits = Lines.remove(text, lines ++ Map.get(removed, path, []))
          {path, Map.get(edits, path, []) ++ directive_edits ++ line_edits}
        end)
    }
  end

  # Collected newest first, so this restores the order.
  defp group(pairs) do
    Enum.reduce(pairs, %{}, fn {path, item}, groups ->
      Map.update(groups, path, [item], &[item | &1])
    end)
  end
end
