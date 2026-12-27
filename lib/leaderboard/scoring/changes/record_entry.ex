defmodule Leaderboard.Scoring.Changes.RecordEntry do
  @moduledoc """
  Fills in the event, checks the participant belongs to it, and marks them as having played.
  A request that was already recorded returns the first entry instead of adding another.
  """
  use Ash.Resource.Change

  require Ash.Query

  alias Leaderboard.Scoring.{GamePlayer, Participant, PointEntry}

  @impl true
  def change(changeset, _opts, _context),
    do: Ash.Changeset.before_action(changeset, &record/1)

  defp record(%{valid?: false} = changeset), do: changeset

  defp record(changeset) do
    event_id = changeset.context.event.id
    participant_id = Ash.Changeset.get_attribute(changeset, :participant_id)

    cond do
      existing = already_recorded(changeset, event_id) ->
        if same?(existing, changeset),
          do: Ash.Changeset.set_result(changeset, {:ok, existing}),
          else:
            Ash.Changeset.add_error(changeset,
              field: :request_id,
              message: "was already used for a different change"
            )

      not participant?(event_id, participant_id) ->
        Ash.Changeset.add_error(changeset,
          field: :participant_id,
          message: "is not part of this event"
        )

      true ->
        GamePlayer.mark_played!(
          Ash.Changeset.get_attribute(changeset, :game_id),
          participant_id,
          event_id
        )

        Ash.Changeset.force_change_attribute(changeset, :event_id, event_id)
    end
  end

  defp already_recorded(changeset, event_id) do
    request_id = Ash.Changeset.get_attribute(changeset, :request_id)

    PointEntry
    |> Ash.Query.filter(request_id == ^request_id and event_id == ^event_id)
    |> Ash.read_one!(authorize?: false)
  end

  defp same?(entry, changeset) do
    Enum.all?([:game_id, :participant_id, :points], fn field ->
      Map.fetch!(entry, field) == Ash.Changeset.get_attribute(changeset, field)
    end)
  end

  defp participant?(event_id, participant_id) do
    Participant
    |> Ash.Query.filter(id == ^participant_id and event_id == ^event_id)
    |> Ash.exists?(authorize?: false)
  end
end
