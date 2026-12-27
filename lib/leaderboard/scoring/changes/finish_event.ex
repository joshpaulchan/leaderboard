defmodule Leaderboard.Scoring.Changes.FinishEvent do
  @moduledoc "Finishes the night, unless first place is tied and nobody accepted the tie."
  use Ash.Resource.Change

  alias Leaderboard.Scoring.Standings

  @impl true
  def change(changeset, _opts, _context) do
    Ash.Changeset.before_action(changeset, fn changeset ->
      accepted? = Ash.Changeset.get_argument(changeset, :accept_tie)
      leaders = changeset.data.id |> Standings.for_event() |> Standings.leaders()

      if accepted? or length(leaders) < 2 do
        Ash.Changeset.force_change_attribute(changeset, :status, :finished)
      else
        Ash.Changeset.add_error(changeset,
          field: :accept_tie,
          message: "#{length(leaders)} players are tied for first"
        )
      end
    end)
  end
end
