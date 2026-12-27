defmodule LeaderboardWeb.AdminSessionController do
  use LeaderboardWeb, :controller

  alias LeaderboardWeb.AdminAuth

  def new(conn, _params) do
    if AdminAuth.signed_in?(get_session(conn)),
      do: redirect(conn, to: ~p"/admin"),
      else: render_form(conn, nil)
  end

  def create(conn, params) do
    case AdminAuth.check(passphrase(params)) do
      :ok ->
        conn |> AdminAuth.sign_in() |> redirect(to: ~p"/admin")

      :wrong ->
        conn |> put_status(:unauthorized) |> render_form("That's not the passphrase.")

      :wait ->
        conn
        |> put_status(:too_many_requests)
        |> render_form("Too many wrong tries. Wait a minute, then try again.")
    end
  end

  def delete(conn, _params), do: conn |> AdminAuth.sign_out() |> redirect(to: ~p"/")

  defp passphrase(%{"passphrase" => value}) when is_binary(value), do: value
  defp passphrase(_params), do: ""

  defp render_form(conn, error), do: render(conn, :new, error: error, page_title: "Sign in")
end
