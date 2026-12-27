defmodule Leaderboard.Scoring.RankChangesTest do
  use ExUnit.Case, async: true

  alias Leaderboard.Scoring.{RankChanges, Standing, Standings}

  defp standings(scores) do
    scores
    |> Enum.map(fn {name, score} -> %Standing{participant_id: name, name: name, score: score} end)
    |> Standings.rank()
  end

  defp diff(old, new), do: RankChanges.diff(standings(old), standings(new))

  test "reports each score change" do
    assert diff([a: 1, b: 0], a: 3, b: -1).points == [{:a, 2}, {:b, -1}]
  end

  test "a new sole leader is reported once they lead alone" do
    assert diff([a: 1, b: 0], a: 1, b: 1).new_leader == nil
    assert diff([a: 1, b: 1], a: 1, b: 2).new_leader == :b
    assert diff([a: 1, b: 2], a: 1, b: 3).new_leader == nil
    assert diff([a: 0, b: 0], a: 0, b: 1).new_leader == :b
  end

  test "climbing three or more places is a comeback" do
    before = [a: 5, b: 4, c: 3, d: 2, e: 1]
    assert diff(before, Keyword.put(before, :e, 6)).comebacks == [{:e, 4}]
    assert diff(before, Keyword.put(before, :d, 5)).comebacks == [{:d, 3}]
    assert diff(before, Keyword.put(before, :c, 6)).comebacks == []
  end

  test "someone joining is not a change" do
    assert diff([a: 1], a: 1, b: 0) == %{points: [], new_leader: nil, comebacks: []}
  end
end
