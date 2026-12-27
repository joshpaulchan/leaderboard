defmodule LeaderboardWeb.AdminLiveTest do
  # Not async: the sign-in limit is shared.
  use LeaderboardWeb.ConnCase, async: false

  import Phoenix.LiveViewTest
  import Leaderboard.Fixtures

  alias Leaderboard.Scoring
  alias LeaderboardWeb.LoginThrottle

  setup do
    LoginThrottle.reset()
    on_exit(&LoginThrottle.reset/0)
  end

  defp sign_in(conn),
    do: conn |> post(~p"/admin/login", %{"passphrase" => "test passphrase"}) |> recycle()

  test "pages need the passphrase", %{conn: conn} do
    {event, _} = night()
    assert {:error, {:redirect, %{to: "/admin/login"}}} = live(conn, ~p"/admin")
    assert {:error, {:redirect, _}} = live(conn, ~p"/admin/events/#{event.id}")
    assert conn |> post(~p"/admin/login", %{"passphrase" => "guess"}) |> html_response(401)
    assert conn |> post(~p"/admin/login", %{"passphrase" => %{"a" => "b"}}) |> html_response(401)
  end

  test "five wrong tries make everyone wait", %{conn: conn} do
    for _ <- 1..5, do: post(conn, ~p"/admin/login", %{"passphrase" => "guess"})

    assert conn
           |> post(~p"/admin/login", %{"passphrase" => "test passphrase"})
           |> html_response(429) =~ "Wait a minute"
  end

  test "signing out ends the session", %{conn: conn} do
    conn = conn |> sign_in() |> delete(~p"/admin/login") |> recycle()
    assert {:error, {:redirect, %{to: "/admin/login"}}} = live(conn, ~p"/admin")
  end

  test "creates a night, adds a new player, and shows both links", %{conn: conn} do
    {:ok, view, _} = conn |> sign_in() |> live(~p"/admin")

    assert view
           |> form("#event-form", %{"name" => "Friday", "quick_points" => "1, lots"})
           |> render_submit() =~ "whole numbers"

    assert view
           |> form("#event-form", %{
             "name" => "Friday",
             "quick_points" => String.duplicate("9", 30)
           })
           |> render_submit() =~ "must be less than"

    {:ok, view, _} =
      view
      |> form("#event-form", %{
        "name" => "Friday",
        "quick_points" => "-1, 1, 5",
        "theme" => "sunset"
      })
      |> render_submit()
      |> follow_redirect(sign_in(build_conn()))

    view |> form("#player-form", %{"name" => "Ana"}) |> render_submit()
    assert has_element?(view, "#participants", "Ana")

    [event] = Scoring.list_events!(actor: admin())
    assert %{theme: :sunset, quick_points: points} = event
    assert Enum.sort(points) == [-1, 1, 5]
    assert has_element?(view, "#board-link", "/events/#{event.public_id}")
    assert has_element?(view, "#score-link", "/score/#{event.scorekeeper_token}")
  end

  test "adds known players and replaces the scoring link", %{conn: conn} do
    {event, _} = night(["Ana"])
    dee = Scoring.create_player!(%{name: "Dee"}, actor: admin())
    {:ok, view, _} = conn |> sign_in() |> live(~p"/admin/events/#{event.id}")
    view |> element("#add-#{dee.id}") |> render_click()
    assert has_element?(view, "#participants", "Dee")

    view |> element("#reset-link") |> render_click()
    refute has_element?(view, "#score-link", event.scorekeeper_token)
  end

  test "nobody joins a finished night", %{conn: conn} do
    {event, [ana | _]} = night(["Ana"])
    score(event, game(event), ana, -1)
    Scoring.finish_event!(event, %{}, actor: keeper(event))
    zed = Scoring.create_player!(%{name: "Zed"}, actor: admin())
    {:ok, view, _} = conn |> sign_in() |> live(~p"/admin/events/#{event.id}")
    refute has_element?(view, "#add-#{zed.id}")
    render_click(view, "add", %{"player" => zed.id})
    assert board(event) == [{"Ana", -1, 1}]
  end

  test "renaming a player updates an open big screen", %{conn: conn} do
    {event, _} = night(["Ana"])
    {:ok, tv, _} = live(conn, ~p"/events/#{event.public_id}")
    [player] = Scoring.list_players!(actor: admin())
    Scoring.update_player!(player, %{name: "Anabel"}, actor: admin())
    Process.sleep(150)
    assert render(tv) =~ "Anabel"
  end

  test "removes someone added by mistake, but not someone with history", %{conn: conn} do
    {event, [ana, ben]} = night(["Ana", "Ben"])
    entry = score(event, game(event), ana, 1)
    Scoring.undo!(entry.id, actor: keeper(event))
    {:ok, view, _} = conn |> sign_in() |> live(~p"/admin/events/#{event.id}")

    refute has_element?(view, "#remove-#{ana.id}")
    assert render_click(view, "remove", %{"participant" => ana.id}) =~ "already have points"
    view |> element("#remove-#{ben.id}") |> render_click()
    assert board(event) == [{"Ana", 0, 1}]
  end

  test "deleting a night removes only that night and closes its screens", %{conn: conn} do
    {event, [ana | _]} = night(["Ana", "Ben"])
    score(event, game(event), ana, 3)
    {other, [zed]} = night(["Zed"])
    score(other, game(other), zed, 4)
    {:ok, tv, _} = live(conn, ~p"/events/#{event.public_id}")
    {:ok, phone, _} = live(conn, ~p"/score/#{event.scorekeeper_token}")
    {:ok, view, _} = conn |> sign_in() |> live(~p"/admin/events/#{event.id}")

    view |> element("#delete-night") |> render_click()
    assert_redirect(view, ~p"/admin")
    assert_redirect(tv, ~p"/", 1000)
    assert_redirect(phone, ~p"/", 1000)
    assert [%{name: "Game Night", id: id}] = Scoring.list_events!(actor: admin())
    assert id == other.id
    assert board(other) == [{"Zed", 4, 1}]
    assert length(Scoring.list_players!(actor: admin())) == 3
  end

  test "a scorekeeper can't remove people or delete the night" do
    {event, [ana | _]} = night(["Ana"])
    assert {:error, _} = Scoring.remove_participant(ana.id, actor: keeper(event))
    assert {:error, _} = Scoring.delete_event(event, actor: keeper(event))
  end

  test "two players can't share a name" do
    ana = Scoring.create_player!(%{name: "Zoë"}, actor: admin())
    assert {:error, error} = Scoring.create_player(%{name: "ZOË "}, actor: admin())
    assert Exception.message(error) =~ "already a player called"
    assert Scoring.update_player!(ana, %{name: "zoë"}, actor: admin()).name == "zoë"
  end

  test "health checks answer without a session", %{conn: conn} do
    assert conn |> get(~p"/healthz") |> response(200) == "ok"
    assert conn |> get(~p"/readyz") |> response(200) == "ok"
  end
end
