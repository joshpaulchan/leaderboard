defmodule LeaderboardWeb.BoardLiveTest do
  use LeaderboardWeb.ConnCase, async: false

  import Phoenix.LiveViewTest
  import Leaderboard.Fixtures

  alias Leaderboard.Scoring

  test "a tap on the phone updates the big screen", %{conn: conn} do
    {event, [ana, ben, _cy]} = night()
    game(event)
    {:ok, tv, _} = live(conn, ~p"/events/#{event.public_id}")
    {:ok, phone, _} = live(conn, ~p"/score/#{event.scorekeeper_token}")

    phone |> element("#score-#{ben.id} button", "+1") |> render_click()

    assert_push_event(
      tv,
      "celebrate",
      %{points: [%{id: id, change: 1}], leader: %{name: "Ben"}},
      1000
    )

    assert id == ben.id
    assert has_element?(tv, "#podium #person-#{ben.id}[data-rank='1']")
    assert has_element?(tv, "#podium #person-#{ana.id}[data-rank='2']")
  end

  test "a correction refreshes the big screen once", %{conn: conn} do
    {event, [ana | _]} = night()
    entry = score(event, game(event), ana, 5)
    {:ok, tv, _} = live(conn, ~p"/events/#{event.public_id}")

    Scoring.correct!(entry.id, 3, actor: keeper(event))

    assert_push_event(tv, "celebrate", %{points: [%{change: -2}]}, 1000)
    refute_push_event(tv, "celebrate", %{}, 200)
  end

  test "finishing shows the winner", %{conn: conn} do
    {event, [ana | _]} = night()
    score(event, game(event), ana, 1)
    {:ok, tv, _} = live(conn, ~p"/events/#{event.public_id}")

    Scoring.finish_event!(event, %{}, actor: keeper(event))

    assert_push_event(tv, "finale", %{}, 1000)
    assert tv |> element("#now-playing") |> render() =~ "Ana wins!"
  end

  test "never gives away the scoring link", %{conn: conn} do
    {event, _} = night()
    html = conn |> get(~p"/events/#{event.public_id}") |> html_response(200)
    refute html =~ event.scorekeeper_token
  end

  test "an unknown link goes home", %{conn: conn} do
    assert {:error, {:redirect, %{to: "/"}}} = live(conn, ~p"/events/nope")
  end
end
