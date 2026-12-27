defmodule LeaderboardWeb.ScoreLiveTest do
  use LeaderboardWeb.ConnCase, async: false

  import Phoenix.LiveViewTest
  import Leaderboard.Fixtures

  alias Leaderboard.Scoring

  defp open(conn, event) do
    {:ok, view, _} = live(conn, ~p"/score/#{event.scorekeeper_token}")
    view
  end

  defp sheet(view, kind), do: render_click(view, "open", %{"sheet" => kind})

  test "points need a game first", %{conn: conn} do
    {event, [ana | _]} = night()
    view = open(conn, event)
    assert has_element?(view, "#no-game")
    assert has_element?(view, "#score-#{ana.id} button[disabled]", "+1")

    # Even a forged tap is refused.
    render_click(view, "score", %{
      "participant" => ana.id,
      "points" => "1",
      "request" => Ecto.UUID.generate()
    })

    assert board(event) == [{"Ana", 0, 1}, {"Ben", 0, 1}, {"Cy", 0, 1}]
  end

  test "starts a game, leaves someone out, and scores in it", %{conn: conn} do
    {event, [ana, ben, cy]} = night()
    view = open(conn, event)
    view |> element("#new-game") |> render_click()

    view
    |> form("#game-form", %{"name" => "Azul", "players" => [ana.id, ben.id]})
    |> render_submit()

    assert has_element?(view, "#current-game", "Azul")
    assert has_element?(view, "#score-#{cy.id}", "Sitting this one out")
    view |> element("#score-#{ana.id} button", "+1") |> render_click()
    assert has_element?(view, "#score-#{ana.id} [data-role=score]", "1")
  end

  test "a new game ends the one before it, unless told not to", %{conn: conn} do
    {event, [ana | _]} = night()
    game(event, "Catan")
    view = open(conn, event)
    statuses = fn -> Map.new(Scoring.list_games!(event.id), &{&1.name, &1.status}) end

    sheet(view, "game")
    view |> form("#game-form", %{"name" => "Azul"}) |> render_submit()
    assert statuses.() == %{"Catan" => :finished, "Azul" => :open}

    sheet(view, "game")
    # An unticked box sends nothing.
    render_submit(view, "save-game", %{"name" => "Go", "players" => [ana.id]})
    assert statuses.() == %{"Catan" => :finished, "Azul" => :open, "Go" => :open}
  end

  test "quick taps on different buttons all count", %{conn: conn} do
    {event, [ana, ben | _]} = night()
    game(event)
    view = open(conn, event)
    # The page's ids don't change until the first tap is answered.
    request = Ecto.UUID.generate()

    for {who, points} <- [{ana, "1"}, {ben, "1"}, {ana, "-1"}, {ben, "1"}] do
      render_click(view, "score", %{
        "participant" => who.id,
        "points" => points,
        "request" => request
      })
    end

    assert {"Ana", 0, 2} in board(event)
    assert {"Ben", 1, 1} in board(event)
  end

  test "a reconnecting phone stays on the game it was scoring", %{conn: conn} do
    {event, _} = night()
    older = game(event, "Older")
    game(event, "Newer")
    view = open(conn, event)
    assert has_element?(view, "#current-game", "Newer")

    sheet(view, "games")
    view |> element("#pick-#{older.id}") |> render_click()
    {:ok, again, _} = live(conn, assert_patch(view))
    assert has_element?(again, "#current-game", "Older")
  end

  test "ending a game twice leaves it ended", %{conn: conn} do
    {event, _} = night()
    game = game(event)
    view = open(conn, event)
    for _ <- 1..2, do: render_click(view, "end-game", %{"game" => game.id})
    assert [%{status: :finished}] = Scoring.list_games!(event.id)
    view |> element("#toggle-game") |> render_click()
    assert [%{status: :open}] = Scoring.list_games!(event.id)
  end

  test "someone scored by mistake can be taken out of the game again", %{conn: conn} do
    {event, [ana, ben | _]} = night()
    game = game(event, "Azul", %{participant_ids: [ben.id]})
    entry = score(event, game, ana, 1)
    Scoring.undo!(entry.id, actor: keeper(event))
    view = open(conn, event)
    sheet(view, "players")
    view |> form("#game-form", %{"players" => [ben.id]}) |> render_submit()
    assert has_element?(view, "#score-#{ana.id}", "Sitting this one out")
  end

  test "the secret link stays out of the state a crash would log", %{conn: conn} do
    {event, _} = night()
    view = open(conn, event)
    render_click(view, "score", %{})
    render_click(view, "custom", %{})
    state = inspect(:sys.get_state(view.pid), limit: :infinity, printable_limit: :infinity)
    refute state =~ event.scorekeeper_token
  end

  test "a repeated tap counts once", %{conn: conn} do
    {event, [ana | _]} = night()
    game(event)
    view = open(conn, event)
    tap = %{"participant" => ana.id, "points" => "1", "request" => Ecto.UUID.generate()}
    render_click(view, "score", tap)
    render_click(view, "score", tap)
    assert [{"Ana", 1, 1} | _] = board(event)
  end

  test "any amount, given or taken, with a reason", %{conn: conn} do
    {event, [ana | _]} = night()
    game(event)
    view = open(conn, event)
    render_click(view, "open", %{"sheet" => "custom", "participant" => ana.id})

    assert view |> form("#amount-form", %{"amount" => "0"}) |> render_submit() =~
             "Enter a whole number"

    view
    |> form("#amount-form", %{
      "amount" => "25",
      "direction" => "take",
      "reason" => "Flipped the table"
    })
    |> render_submit()

    refute has_element?(view, "#sheet")
    assert {"Ana", -25, 3} in board(event)
    assert has_element?(view, "#history", "Flipped the table")
  end

  test "undo and change from the history", %{conn: conn} do
    {event, [ana | _]} = night()
    game = game(event)
    first = score(event, game, ana, 5)
    second = score(event, game, ana, 1)
    view = open(conn, event)

    refute view |> element("#entry-#{second.id}") |> render() =~ ~r/true|false/
    view |> element("#entry-#{second.id} button", "Undo") |> render_click()
    assert has_element?(view, "#entry-#{second.id}", "undone")

    view |> element("#entry-#{first.id} button", "Change") |> render_click()
    view |> form("#amount-form", %{"amount" => "7"}) |> render_submit()
    assert [{"Ana", 7, 1} | _] = board(event)
  end

  test "finishing locks scoring until the night is reopened", %{conn: conn} do
    {event, [ana | _]} = night()
    score(event, game(event), ana, 1)
    view = open(conn, event)
    view |> element("#finish-night") |> render_click()
    view |> element("#confirm-finish") |> render_click()
    assert has_element?(view, "#finished", "Ana wins!")
    refute has_element?(view, "#score-#{ana.id} button")

    view |> element("#reopen") |> render_click()
    assert has_element?(view, "#score-#{ana.id} button", "+1")
  end

  test "a tie offers a tiebreaker with just the tied players, or a shared win", %{conn: conn} do
    {event, [ana, ben, cy]} = night()
    game = game(event)
    score(event, game, ana, 2)
    score(event, game, ben, 2)
    view = open(conn, event)

    view |> element("#finish-night") |> render_click()
    view |> element("#tiebreaker") |> render_click()
    assert has_element?(view, "#game-form input[value='#{ana.id}'][checked]")
    refute has_element?(view, "#game-form input[value='#{cy.id}'][checked]")

    sheet(view, "finish")
    view |> element("#co-winners") |> render_click()
    assert has_element?(view, "#finished", "Ana and Ben share the win!")
  end

  test "a replaced link stops working on an open phone", %{conn: conn} do
    {event, _} = night()
    view = open(conn, event)
    Scoring.reset_scorekeeper_token!(event, actor: admin())
    assert_redirect(view, ~p"/", 1000)
    assert {:error, {:redirect, %{to: "/"}}} = live(conn, ~p"/score/#{event.scorekeeper_token}")
  end

  test "another night's people and entries can't be touched", %{conn: conn} do
    {event, _} = night()
    {other, [zed | _]} = night(["Zed"])
    entry = score(other, game(other), zed, 4)
    game(event)
    view = open(conn, event)
    tap = %{"participant" => zed.id, "points" => "1", "request" => Ecto.UUID.generate()}
    render_click(view, "score", tap)
    render_click(view, "undo", %{"entry" => entry.id})
    assert board(other) == [{"Zed", 4, 1}]
  end
end
