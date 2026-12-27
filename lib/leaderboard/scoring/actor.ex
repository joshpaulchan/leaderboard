defmodule Leaderboard.Scoring.Actor do
  @moduledoc """
  Who is making a change: the admin, or whoever holds one event's scorekeeper link.
  """
  @enforce_keys [:role]
  defstruct [:role, :event_id]

  def admin, do: %__MODULE__{role: :admin}
  def scorekeeper(%{id: event_id}), do: %__MODULE__{role: :scorekeeper, event_id: event_id}
end
