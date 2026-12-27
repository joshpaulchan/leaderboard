defmodule Leaderboard.Scoring.EventTest do
  use Leaderboard.DataCase, async: false

  import Leaderboard.Fixtures

  alias Leaderboard.Scoring

  describe "standings" do
    test "tied players share a rank and the next rank is skipped" do
      {event, [ana, ben, cy]} = night()
      game = game(event)
      score(event, game, ana, 1)
      score(event, game, cy, 2)
      score(event, game, ben, 2)

      assert board(event) == [{"Ben", 2, 1}, {"Cy", 2, 1}, {"Ana", 1, 3}]
    end

    test "include people without points, and count one night only" do
      {first, [ana | _]} = night()
      score(first, game(first), ana, 4)

      second = Scoring.create_event!(%{name: "Next week"}, actor: admin())
      Scoring.add_participant!(second.id, ana.player_id, actor: admin())

      assert {"Ben", 0, 2} in board(first)
      assert board(second) == [{"Ana", 0, 1}]
    end
  end

  describe "streaks" do
    setup do
      {event, [ana, ben, _]} = night()
      %{event: event, ana: ana, ben: ben}
    end

    defp streaks(event),
      do: for(s <- Scoring.standings(event.id), s.streak?, do: s.name)

    test "need gains in the last three games played", c do
      for name <- ~w(One Two), do: score(c.event, game(c.event, name), c.ana, 1)
      assert streaks(c.event) == []
      score(c.event, game(c.event, "Three"), c.ana, 1)
      assert streaks(c.event) == ["Ana"]
    end

    test "skip games sat out, and ignore a game still being played", c do
      for name <- ~w(One Two), do: score(c.event, game(c.event, name), c.ana, 1)
      score(c.event, game(c.event, "Sat out", %{participant_ids: [c.ben.id]}), c.ben, 1)
      score(c.event, game(c.event, "Three"), c.ana, 1)
      game(c.event, "In progress")
      assert streaks(c.event) == ["Ana"]
    end

    test "break on a game played for nothing", c do
      for name <- ~w(One Two Three), do: score(c.event, game(c.event, name), c.ana, 1)
      score(c.event, game(c.event, "Lost"), c.ben, 1)
      assert streaks(c.event) == []
    end
  end

  describe "finishing a night" do
    test "locks scoring until it is reopened" do
      {event, [ana, ben, _]} = night()
      game = game(event)
      entry = score(event, game, ana, 1)
      actor = keeper(event)
      event = Scoring.finish_event!(event, actor: actor)
      assert event.status == :finished

      for result <- [
            Scoring.record_points(game.id, ben.id, 1, %{}, actor: actor),
            Scoring.undo(entry.id, actor: actor),
            Scoring.correct(entry.id, 5, actor: actor),
            Scoring.create_game(event.id, "Late", %{}, actor: actor),
            Scoring.set_game_players(game, [ana.id], actor: actor)
          ] do
        assert {:error, error} = result
        assert Exception.message(error) =~ "is finished"
      end

      event = Scoring.reopen_event!(event, actor: actor)
      assert event.status == :open
      assert score(event, game, ben, 1)
    end

    test "a tie for first must be accepted as co-winners" do
      {event, [ana, ben, _]} = night()
      game = game(event)
      score(event, game, ana, 1)
      score(event, game, ben, 1)

      assert {:error, error} = Scoring.finish_event(event, actor: keeper(event))
      assert Exception.message(error) =~ "tied for first"

      assert %{status: :finished} =
               Scoring.finish_event!(event, %{accept_tie: true}, actor: keeper(event))
    end
  end

  describe "links" do
    test "are random, and the public lookup never carries the scorekeeper token" do
      {event, _} = night()
      assert String.length(event.scorekeeper_token) >= 32
      refute event.public_id == event.scorekeeper_token

      public = Scoring.get_event_by_public_id!(event.public_id)
      assert public.id == event.id
      assert %Ash.NotLoaded{} = public.scorekeeper_token
      refute inspect(event) =~ event.scorekeeper_token
    end

    test "replacing the scorekeeper link disables the old one" do
      {event, _} = night()
      new = Scoring.reset_scorekeeper_token!(event, actor: admin())

      assert {:error, _} = Scoring.get_event_by_token(event.scorekeeper_token)
      assert Scoring.get_event_by_token!(new.scorekeeper_token).id == event.id
    end
  end

  test "only an admin sets up nights and people" do
    {event, _} = night()

    for actor <- [nil, keeper(event)] do
      assert {:error, %Ash.Error.Forbidden{}} = Scoring.create_event(%{name: "X"}, actor: actor)
      assert {:error, %Ash.Error.Forbidden{}} = Scoring.create_player(%{name: "X"}, actor: actor)

      assert {:error, %Ash.Error.Forbidden{}} =
               Scoring.reset_scorekeeper_token(event, actor: actor)
    end

    {other, _} = night()
    assert {:error, %Ash.Error.Forbidden{}} = Scoring.finish_event(event, actor: keeper(other))

    assert {:error, %Ash.Error.Forbidden{}} =
             Scoring.create_game(event.id, "Catan", %{}, actor: keeper(other))
  end

  test "quick points must be useful buttons" do
    for bad <- [[], [0], [1, 1], Enum.to_list(1..7)] do
      assert {:error, _} =
               Scoring.create_event(%{name: "X", quick_points: bad}, actor: admin())
    end
  end
end
