defmodule Leaderboard.Scoring.CorrectEntry do
  @moduledoc "Replaces an entry's amount by undoing it and recording the new one, all or nothing."
  use Ash.Resource.Actions.Implementation

  alias Leaderboard.Scoring
  alias Leaderboard.Scoring.PointEntry

  @impl true
  def run(input, _opts, context) do
    %{entry_id: entry_id, points: points} = input.arguments
    opts = [actor: context.actor]

    with {:ok, entry} <- Ash.get(PointEntry, entry_id, authorize?: false),
         {:ok, _reversal} <- Scoring.undo(entry_id, opts) do
      Scoring.record_points(
        entry.game_id,
        entry.participant_id,
        points,
        %{reason: entry.reason},
        opts
      )
    end
  end
end
