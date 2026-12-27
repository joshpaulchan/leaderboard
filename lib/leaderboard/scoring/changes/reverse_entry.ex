defmodule Leaderboard.Scoring.Changes.ReverseEntry do
  @moduledoc "Turns the new entry into the exact opposite of the one being undone."
  use Ash.Resource.Change

  require Ash.Query

  alias Leaderboard.Scoring.PointEntry

  @impl true
  def change(changeset, _opts, _context),
    do: Ash.Changeset.before_action(changeset, &reverse/1)

  defp reverse(%{valid?: false} = changeset), do: changeset

  defp reverse(changeset) do
    entry_id = Ash.Changeset.get_argument(changeset, :entry_id)
    entry = Ash.get!(PointEntry, entry_id, authorize?: false)

    cond do
      entry.kind == :reversal ->
        Ash.Changeset.add_error(changeset,
          message: "an undo cannot be undone; add points instead"
        )

      reversed?(entry_id) ->
        Ash.Changeset.add_error(changeset, message: "this entry has already been undone")

      true ->
        Ash.Changeset.force_change_attributes(changeset, %{
          kind: :reversal,
          reverses_id: entry.id,
          event_id: entry.event_id,
          game_id: entry.game_id,
          participant_id: entry.participant_id,
          points: -entry.points,
          reason: entry.reason
        })
    end
  end

  defp reversed?(entry_id) do
    PointEntry
    |> Ash.Query.filter(reverses_id == ^entry_id)
    |> Ash.exists?(authorize?: false)
  end
end
