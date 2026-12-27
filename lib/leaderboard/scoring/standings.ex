defmodule Leaderboard.Scoring.Standings do
  @moduledoc "Works out who is winning a night, and who is on a streak."
  require Ash.Query

  alias Leaderboard.Scoring.{Game, Participant, Standing}

  @streak_length 3

  def for_event(event_id) do
    streaks = event_id |> games() |> streaks()

    Participant
    |> Ash.Query.filter(event_id == ^event_id)
    |> Ash.Query.load([:score, :player])
    |> Ash.read!(authorize?: false)
    |> Enum.map(fn %{player: player} = participant ->
      %Standing{
        participant_id: participant.id,
        name: player.name,
        emoji: player.emoji,
        color: player.color,
        score: participant.score,
        streak?: participant.id in streaks
      }
    end)
    |> rank()
  end

  @doc "Sorts by score, then name. Equal scores share a rank and the next rank is skipped."
  def rank(standings) do
    scores = Enum.map(standings, & &1.score)

    standings
    |> Enum.sort_by(&{-&1.score, &1.name, &1.participant_id})
    |> Enum.map(fn standing ->
      %{standing | rank: 1 + Enum.count(scores, &(&1 > standing.score))}
    end)
  end

  @doc "Everyone in first place."
  def leaders(standings), do: Enum.filter(standings, &(&1.rank == 1))

  defp games(event_id) do
    Game
    |> Ash.Query.filter(event_id == ^event_id)
    |> Ash.Query.sort(inserted_at: :desc)
    |> Ash.Query.load([:entries, :game_players])
    |> Ash.read!(authorize?: false)
  end

  # Gained points overall in each of the last three games they played. A game counts once it
  # is finished or anyone has points in it, so starting a new one does not end a streak.
  defp streaks(games) do
    decided = Enum.filter(games, &(&1.status == :finished or &1.entries != []))

    for id <-
          decided
          |> Enum.flat_map(& &1.game_players)
          |> Enum.map(& &1.participant_id)
          |> Enum.uniq(),
        last = decided |> Enum.filter(&played?(&1, id)) |> Enum.take(@streak_length),
        length(last) == @streak_length,
        Enum.all?(last, &(total(&1, id) > 0)),
        into: MapSet.new(),
        do: id
  end

  defp played?(game, id), do: Enum.any?(game.game_players, &(&1.participant_id == id))

  defp total(game, id),
    do: Enum.sum(for entry <- game.entries, entry.participant_id == id, do: entry.points)
end
