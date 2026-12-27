defmodule Leaderboard.Scoring.Changes.AnnouncePlayer do
  @moduledoc "Tells the screens of every event a player is in that their name or look changed."
  use Ash.Resource.Change

  require Ash.Query

  alias Leaderboard.Scoring.Participant

  @impl true
  def change(changeset, _opts, _context) do
    Ash.Changeset.after_transaction(changeset, fn
      _changeset, {:ok, player} ->
        Participant
        |> Ash.Query.filter(player_id == ^player.id)
        |> Ash.read!(authorize?: false)
        |> Enum.each(&LeaderboardWeb.Endpoint.broadcast("event:#{&1.event_id}", "player", %{}))

        {:ok, player}

      _changeset, error ->
        error
    end)
  end
end
