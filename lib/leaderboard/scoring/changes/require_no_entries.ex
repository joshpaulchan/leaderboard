defmodule Leaderboard.Scoring.Changes.RequireNoEntries do
  @moduledoc "Refuses to remove a participant who appears in the night's history."
  use Ash.Resource.Change

  require Ash.Query

  alias Leaderboard.Scoring.PointEntry

  @impl true
  def change(changeset, _opts, _context) do
    Ash.Changeset.before_action(changeset, fn changeset ->
      if PointEntry
         |> Ash.Query.filter(participant_id == ^changeset.data.id)
         |> Ash.exists?(authorize?: false) do
        Ash.Changeset.add_error(changeset, message: "they already have points in the history")
      else
        changeset
      end
    end)
  end
end
