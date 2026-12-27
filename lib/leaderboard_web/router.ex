defmodule LeaderboardWeb.Router do
  use LeaderboardWeb, :router

  pipeline :browser do
    plug :accepts, ["html"]
    plug :fetch_session
    plug :fetch_live_flash
    plug :put_root_layout, html: {LeaderboardWeb.Layouts, :root}
    plug :protect_from_forgery

    # Links carry secrets, so they are never sent on to other sites or indexed.
    plug :put_secure_browser_headers, %{
      "referrer-policy" => "same-origin",
      "x-robots-tag" => "noindex"
    }
  end

  scope "/", LeaderboardWeb do
    get "/healthz", HealthController, :live
    get "/readyz", HealthController, :ready
  end

  scope "/", LeaderboardWeb do
    pipe_through :browser

    get "/", HomeController, :show
    get "/admin/login", AdminSessionController, :new
    post "/admin/login", AdminSessionController, :create
    delete "/admin/login", AdminSessionController, :delete

    live_session :guest do
      live "/events/:public_id", BoardLive
      live "/score/:token", ScoreLive
    end

    live_session :admin, on_mount: {LeaderboardWeb.AdminAuth, :require_admin} do
      live "/admin", AdminLive
      live "/admin/events/:id", AdminEventLive
    end
  end
end
