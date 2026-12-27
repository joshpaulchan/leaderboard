defmodule Leaderboard.Scoring.ConcurrencyTest do
  # Uses real, separate database connections, so it cannot share the sandbox.
  use ExUnit.Case, async: false

  import Leaderboard.Fixtures

  alias Ecto.Adapters.SQL.Sandbox
  alias Leaderboard.{Repo, Scoring}
  alias Leaderboard.Scoring.{Event, Player}

  setup do
    Sandbox.mode(Repo, :auto)

    on_exit(fn ->
      Repo.delete_all(Event)
      Repo.delete_all(Player)
      Sandbox.mode(Repo, :manual)
    end)
  end

  test "simultaneous undos of one entry reverse it once" do
    {event, [ana | _]} = night()
    entry = score(event, game(event), ana, 5)

    results = race(fn -> Scoring.undo(entry.id, actor: keeper(event)) end)

    assert Enum.count(results, &match?({:ok, _}, &1)) == 1
    assert {"Ana", 0, 1} in board(event)
  end

  test "simultaneous copies of one request count once" do
    {event, [ana | _]} = night()
    game = game(event)
    attrs = %{request_id: Ecto.UUID.generate()}

    results =
      race(fn -> Scoring.record_points(game.id, ana.id, 1, attrs, actor: keeper(event)) end)

    assert Enum.all?(results, &match?({:ok, _}, &1))
    assert {"Ana", 1, 1} in board(event)
  end

  test "simultaneous players with one name are saved once" do
    results = race(fn -> Scoring.create_player(%{name: "Zoë"}, actor: admin()) end)

    assert Enum.count(results, &match?({:ok, _}, &1)) == 1
    assert length(Scoring.list_players!(actor: admin())) == 1
  end

  test "someone scored while being removed is either gone or keeps the point" do
    {event, [ana, ben]} = night(["Ana", "Ben"])
    game = game(event)

    [scored, removed] =
      [
        fn -> Scoring.record_points(game.id, ana.id, 1, %{}, actor: keeper(event)) end,
        fn -> Scoring.remove_participant(ana.id, actor: admin()) end
      ]
      |> Enum.map(&Task.async/1)
      |> Task.await_many()

    case removed do
      :ok ->
        assert {:error, _} = scored
        assert board(event) == [{"Ben", 0, 1}]

      {:error, _} ->
        assert {:ok, _} = scored
        assert {"Ana", 1, 1} in board(event)
    end

    assert ben.event_id == event.id
  end

  defp race(fun) do
    1..6 |> Enum.map(fn _ -> Task.async(fun) end) |> Task.await_many()
  end
end
