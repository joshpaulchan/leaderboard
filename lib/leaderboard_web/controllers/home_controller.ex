defmodule LeaderboardWeb.HomeController do
  use LeaderboardWeb, :controller

  def show(conn, _params), do: render(conn, :show)
end
