defmodule LeaderboardWeb.PageController do
  use LeaderboardWeb, :controller

  def home(conn, _params) do
    render(conn, :home)
  end
end
