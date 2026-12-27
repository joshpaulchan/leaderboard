defmodule Leaderboard.Scoring.PointEntryTest do
  use Leaderboard.DataCase, async: true

  import Leaderboard.Fixtures

  alias Leaderboard.Scoring

  setup do
    {event, [ana, ben, cy]} = night()
    %{event: event, game: game(event), ana: ana, ben: ben, cy: cy, actor: keeper(event)}
  end

  describe "recording points" do
    test "takes any whole number except zero", c do
      for points <- [1, -1, 25, -10], do: score(c.event, c.game, c.ana, points)
      assert {"Ana", 15, 1} in board(c.event)

      assert {:error, error} = Scoring.record_points(c.game.id, c.ana.id, 0, %{}, actor: c.actor)
      assert Exception.message(error) =~ "must not be zero"
    end

    test "requires a game", c do
      assert {:error, %Ash.Error.Invalid{}} =
               Scoring.record_points(nil, c.ana.id, 1, %{}, actor: c.actor)

      assert board(c.event) |> Enum.all?(fn {_, score, _} -> score == 0 end)
    end

    test "the database itself refuses an entry without a game", c do
      entry = score(c.event, c.game, c.ana, 1)
      assert refused(entry, game_id: nil) =~ ~r/not_null_violation|NOT NULL constraint/
    end

    test "the database itself refuses a participant from another night", c do
      entry = score(c.event, c.game, c.ana, 1)
      {_other, [stranger | _]} = night()

      assert refused(entry, participant_id: stranger.id) =~
               ~r/foreign_key_violation|FOREIGN KEY constraint/
    end

    test "the database itself refuses zero points", c do
      entry = score(c.event, c.game, c.ana, 1)
      assert refused(entry, points: 0) =~ "points_not_zero"
    end

    test "the database itself refuses a reversal of nothing", c do
      entry = score(c.event, c.game, c.ana, 1)
      assert refused(entry, kind: :reversal) =~ "only_reversals_reverse"
    end

    test "rejects a participant from another night", c do
      {_other, [stranger | _]} = night()

      assert {:error, error} =
               Scoring.record_points(c.game.id, stranger.id, 1, %{}, actor: c.actor)

      assert Exception.message(error) =~ "is not part of this event"
    end

    test "a repeated request counts once", c do
      id = Ecto.UUID.generate()
      first = score(c.event, c.game, c.ana, 1, %{request_id: id})
      again = score(c.event, c.game, c.ana, 1, %{request_id: id})

      assert first.id == again.id
      assert {"Ana", 1, 1} in board(c.event)
    end

    test "marks the participant as having played", c do
      game = game(c.event, "Azul", %{participant_ids: [c.ben.id]})
      score(c.event, game, c.ana, 1)

      assert Enum.sort(player_ids(game)) == Enum.sort([c.ana.id, c.ben.id])
    end
  end

  describe "undo" do
    test "adds a reversal and restores the total", c do
      entry = score(c.event, c.game, c.ana, 5)
      reversal = Scoring.undo!(entry.id, actor: c.actor)

      assert %{points: -5, kind: :reversal} = reversal
      assert {reversal.game_id, reversal.participant_id} == {c.game.id, c.ana.id}
      assert {"Ana", 0, 1} in board(c.event)
      assert [%{undone?: false}, %{undone?: true}] = Scoring.history!(c.event.id)
    end

    test "works once per entry, and not on a reversal", c do
      entry = score(c.event, c.game, c.ana, 5)
      reversal = Scoring.undo!(entry.id, actor: c.actor)

      assert {:error, error} = Scoring.undo(entry.id, actor: c.actor)
      assert Exception.message(error) =~ "already been undone"
      assert {:error, error} = Scoring.undo(reversal.id, actor: c.actor)
      assert Exception.message(error) =~ "cannot be undone"
      assert {"Ana", 0, 1} in board(c.event)
    end
  end

  describe "correct" do
    test "replaces the amount and keeps the history", c do
      entry = score(c.event, c.game, c.ana, 1, %{reason: "won"})
      new = Scoring.correct!(entry.id, 3, actor: c.actor)

      assert %{points: 3, kind: :score, reason: "won"} = new
      assert {"Ana", 3, 1} in board(c.event)

      assert c.event.id |> Scoring.history!() |> Enum.map(& &1.points) |> Enum.sort() == [
               -1,
               1,
               3
             ]
    end

    test "leaves nothing behind when the new amount is invalid", c do
      entry = score(c.event, c.game, c.ana, 1)

      assert {:error, _} = Scoring.correct(entry.id, 0, actor: c.actor)
      assert {"Ana", 1, 1} in board(c.event)
      assert length(Scoring.history!(c.event.id)) == 1
    end
  end

  describe "who may score" do
    test "only this night's scorekeeper or an admin", c do
      {other, _} = night()

      for actor <- [nil, keeper(other)] do
        assert {:error, %Ash.Error.Forbidden{}} =
                 Scoring.record_points(c.game.id, c.ana.id, 1, %{}, actor: actor)
      end

      entry = score(c.event, c.game, c.ana, 1)

      for actor <- [nil, keeper(other)] do
        assert {:error, %Ash.Error.Forbidden{}} = Scoring.undo(entry.id, actor: actor)
        assert {:error, %Ash.Error.Forbidden{}} = Scoring.correct(entry.id, 9, actor: actor)
      end

      assert Scoring.record_points!(c.game.id, c.ana.id, 1, %{}, actor: admin())
      assert {"Ana", 2, 1} in board(c.event)
    end
  end

  test "every change is announced on the event's topic", c do
    LeaderboardWeb.Endpoint.subscribe("event:#{c.event.id}")
    entry = score(c.event, c.game, c.ana, 1)
    assert_receive %Phoenix.Socket.Broadcast{event: "record"}
    Scoring.correct!(entry.id, 2, actor: c.actor)
    assert_receive %Phoenix.Socket.Broadcast{event: "undo"}
    assert_receive %Phoenix.Socket.Broadcast{event: "record"}
  end

  defp player_ids(game) do
    Ash.load!(game, :game_players, authorize?: false).game_players
    |> Enum.map(& &1.participant_id)
  end

  # Changes the row without going through the app, and returns the database's complaint.
  defp refused(entry, changes) do
    Scoring.PointEntry
    |> where(id: ^entry.id)
    |> Repo.update_all(set: changes)
    |> then(&flunk("saved: #{inspect(&1)}"))
  rescue
    error in [Postgrex.Error, Exqlite.Error] -> Exception.message(error)
  end
end
