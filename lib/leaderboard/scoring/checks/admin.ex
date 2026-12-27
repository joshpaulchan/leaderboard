defmodule Leaderboard.Scoring.Checks.Admin do
  @moduledoc "Passes for the admin."
  use Ash.Policy.SimpleCheck

  alias Leaderboard.Scoring.Actor

  @impl true
  def describe(_opts), do: "actor is the admin"

  @impl true
  def match?(actor, _context, _opts), do: match?(%Actor{role: :admin}, actor)
end
