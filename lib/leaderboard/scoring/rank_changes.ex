defmodule Leaderboard.Scoring.RankChanges do
  @moduledoc "Compares two sets of standings to decide what the big screen celebrates."

  alias Leaderboard.Scoring.Standings

  @comeback_places 3

  @doc """
  Returns `points` as `{participant_id, change}`, the `new_leader` if someone now leads
  alone who did not before, and `comebacks` as `{participant_id, places_climbed}`.
  """
  def diff(old, new) do
    before = Map.new(old, &{&1.participant_id, &1})
    both = for now <- new, was = before[now.participant_id], do: {was, now}

    %{
      points:
        for(
          {was, now} <- both,
          was.score != now.score,
          do: {now.participant_id, now.score - was.score}
        ),
      new_leader: new_leader(sole_leader(old), sole_leader(new), before),
      comebacks:
        for(
          {was, now} <- both,
          was.rank - now.rank >= @comeback_places,
          do: {now.participant_id, was.rank - now.rank}
        )
    }
  end

  defp new_leader(same, same, _before), do: nil
  defp new_leader(_was, now, before), do: if(is_map_key(before, now), do: now)

  defp sole_leader(standings) do
    case Standings.leaders(standings) do
      [leader] -> leader.participant_id
      _ -> nil
    end
  end
end
