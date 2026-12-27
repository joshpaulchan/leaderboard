defmodule LeaderboardWeb.HealthController do
  use LeaderboardWeb, :controller

  @doc "The app is running."
  def live(conn, _params), do: text(conn, "ok")

  @doc "The app can also reach its database."
  def ready(conn, _params) do
    case Leaderboard.Repo.query("select 1", [], timeout: 2_000, log: false) do
      {:ok, _} -> text(conn, "ok")
      {:error, _} -> conn |> put_status(:service_unavailable) |> text("database unavailable")
    end
  end
end
