defmodule Leaderboard.Scoring.EventLock do
  @moduledoc """
  Finds the event a change belongs to, and locks it.

  Every score-changing action locks its event row first. Changes within one event therefore
  run one at a time, which makes "undo once", "count a request once" and "nothing changes
  after the finish" hold even when two arrive together.
  """
  require Ash.Query

  alias Leaderboard.Database
  alias Leaderboard.Scoring.{Event, Game, Participant, PointEntry}

  @doc "The id of the event a changeset or action input belongs to, or nil."
  def event_id(%Ash.Changeset{resource: Event, data: event}), do: event.id

  def event_id(%Ash.Changeset{resource: resource} = changeset)
      when resource in [Game, Participant],
      do: Ash.Changeset.get_attribute(changeset, :event_id)

  def event_id(%Ash.Changeset{resource: PointEntry} = changeset) do
    case Ash.Changeset.get_argument(changeset, :entry_id) do
      nil -> changeset |> Ash.Changeset.get_attribute(:game_id) |> event_of(Game)
      entry_id -> event_of(entry_id, PointEntry)
    end
  end

  def event_id(%Ash.ActionInput{resource: PointEntry} = input),
    do: input |> Ash.ActionInput.get_argument(:entry_id) |> event_of(PointEntry)

  @doc "Locks the event until the transaction ends and returns it as it now stands."
  def lock(nil), do: nil

  def lock(event_id) do
    Event
    |> Ash.Query.filter(id == ^event_id)
    |> Database.lock_rows()
    |> Ash.read_one!(authorize?: false)
  end

  defp event_of(nil, _resource), do: nil

  defp event_of(id, resource) do
    case Ash.get(resource, id, authorize?: false, error?: false) do
      {:ok, %{event_id: event_id}} -> event_id
      _ -> nil
    end
  end
end
