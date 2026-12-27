defmodule Leaderboard.Scoring.Changes.RequireOpenEvent do
  @moduledoc "Locks the event and refuses the change if the night is finished."
  use Ash.Resource.Change

  alias Leaderboard.Scoring.EventLock

  @impl true
  def change(changeset, _opts, _context) do
    Ash.Changeset.before_action(changeset, fn changeset ->
      case changeset |> EventLock.event_id() |> EventLock.lock() do
        nil ->
          Ash.Changeset.add_error(changeset, message: "event not found")

        %{status: :finished} ->
          Ash.Changeset.add_error(changeset, message: "this event is finished")

        event ->
          Ash.Changeset.put_context(changeset, :event, event)
      end
    end)
  end
end
