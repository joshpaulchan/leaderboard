defmodule Leaderboard.Scoring.Checks.Scorekeeper do
  @moduledoc "Passes for the scorekeeper of the event that the change belongs to."
  use Ash.Policy.SimpleCheck

  alias Leaderboard.Scoring.{Actor, EventLock}

  @impl true
  def describe(_opts), do: "actor is this event's scorekeeper"

  @impl true
  def match?(%Actor{role: :scorekeeper, event_id: id}, %{subject: subject}, _opts)
      when is_binary(id),
      do: EventLock.event_id(subject) == id

  def match?(_actor, _context, _opts), do: false
end
