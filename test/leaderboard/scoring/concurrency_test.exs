defmodule Leaderboard.Scoring.ConcurrencyTest do
  # Uses real, separate database connections, so it cannot share the sandbox.
  use ExUnit.Case, async: false

  import Leaderboard.Fixtures

  alias Ecto.Adapters.SQL.Sandbox
  alias Leaderboard.{Repo, Scoring}

  setup do
    Sandbox.mode(Repo, :auto)

    on_exit(fn ->
      Repo.query!("delete from events")
      Repo.query!("delete from players")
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

  defp race(fun) do
    1..6 |> Enum.map(fn _ -> Task.async(fun) end) |> Task.await_many()
  end
end
