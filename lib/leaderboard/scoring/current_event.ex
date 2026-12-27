defmodule Leaderboard.Scoring.CurrentEvent do
  @moduledoc """
  Finds the event a change belongs to, as it stands once this change has its turn.

  SQLite lets one writer in at a time, and every scoring action takes that turn when its
  transaction begins (`c:AshSqlite.Repo.write_transactions?/0`). Reading the event inside the
  transaction is therefore enough to make "undo once", "count a request once" and "nothing
  changes after the finish" hold even when two arrive together.

  On a database with several writers, such as Postgres, this read must also lock the row.
  """
  require Ash.Query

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

  @doc "The event as it now stands. Call this inside the action's transaction."
  def fetch(nil), do: nil

  def fetch(event_id) do
    Event
    |> Ash.Query.filter(id == ^event_id)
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
