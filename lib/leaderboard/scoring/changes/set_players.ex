defmodule Leaderboard.Scoring.Changes.SetPlayers do
  @moduledoc """
  Saves who plays a game: the given participants, or everyone when none are given.
  Anyone who already has points in the game, not counting undone ones, stays in it.
  """
  use Ash.Resource.Change

  require Ash.Query

  alias Leaderboard.Scoring.{GamePlayer, Participant, PointEntry}

  @impl true
  def change(changeset, _opts, _context) do
    Ash.Changeset.after_action(changeset, fn changeset, game ->
      everyone = ids(Participant, game.event_id)

      wanted =
        case Ash.Changeset.get_argument(changeset, :participant_ids) do
          nil -> everyone
          chosen -> chosen
        end

      if wanted -- everyone == [] do
        save(game, Enum.uniq(wanted ++ scored(game)))
        {:ok, game}
      else
        {:error,
         Ash.Error.Changes.InvalidArgument.exception(
           field: :participant_ids,
           message: "includes someone who is not part of this event"
         )}
      end
    end)
  end

  defp save(game, wanted) do
    GamePlayer
    |> Ash.Query.filter(game_id == ^game.id and participant_id not in ^wanted)
    |> Ash.bulk_destroy!(:destroy, %{},
      authorize?: false,
      strategy: :stream,
      allow_stream_with: :full_read
    )

    for id <- wanted, do: GamePlayer.mark_played!(game.id, id, game.event_id)
  end

  defp ids(resource, event_id) do
    resource
    |> Ash.Query.filter(event_id == ^event_id)
    |> Ash.read!(authorize?: false)
    |> Enum.map(& &1.id)
  end

  defp scored(game) do
    PointEntry
    |> Ash.Query.filter(game_id == ^game.id and kind == :score and not undone?)
    |> Ash.read!(authorize?: false)
    |> Enum.map(& &1.participant_id)
  end
end
