defmodule Leaderboard.Fixtures do
  @moduledoc "Builds game nights for tests."
  alias Leaderboard.Scoring
  alias Leaderboard.Scoring.Actor

  def admin, do: Actor.admin()
  def keeper(event), do: Actor.scorekeeper(event)

  @doc "An event with one participant per name, returned in the same order."
  def night(names \\ ["Ana", "Ben", "Cy"], attrs \\ %{}) do
    event =
      Scoring.create_event!(Map.merge(%{name: "Game Night"}, attrs), actor: admin())

    people =
      for name <- names do
        player =
          Enum.find(Scoring.list_players!(actor: admin()), &(&1.name == name)) ||
            Scoring.create_player!(%{name: name}, actor: admin())

        Scoring.add_participant!(event.id, player.id, actor: admin())
      end

    {event, people}
  end

  def game(event, name \\ "Catan", attrs \\ %{}) do
    Scoring.create_game!(event.id, name, attrs, actor: keeper(event))
  end

  def score(event, game, participant, points, attrs \\ %{}) do
    Scoring.record_points!(game.id, participant.id, points, attrs, actor: keeper(event))
  end

  @doc "`[{name, score, rank}]` for the event, in display order."
  def board(event) do
    for s <- Scoring.standings(event.id), do: {s.name, s.score, s.rank}
  end
end
