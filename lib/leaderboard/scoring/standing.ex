defmodule Leaderboard.Scoring.Standing do
  @moduledoc "One line of the leaderboard."
  defstruct [:participant_id, :name, :emoji, :color, score: 0, rank: 1, streak?: false]
end
