defmodule LeaderboardWeb.AdminAuth do
  @moduledoc """
  Signs the admin in with the shared passphrase. The session holds a fingerprint of the
  passphrase, so changing it signs everyone out.
  """
  use LeaderboardWeb, :verified_routes

  import Plug.Conn

  alias Leaderboard.Scoring.Actor
  alias LeaderboardWeb.LoginThrottle

  @session_key "admin"

  @doc "Checks a passphrase: `:ok`, `:wrong`, or `:wait` after too many wrong ones."
  def check(given) when is_binary(given) do
    cond do
      not LoginThrottle.allow?() ->
        :wait

      Plug.Crypto.secure_compare(fingerprint(given), fingerprint()) ->
        LoginThrottle.reset()
        :ok

      true ->
        LoginThrottle.record_failure()
        :wrong
    end
  end

  def sign_in(conn) do
    conn |> configure_session(renew: true) |> put_session(@session_key, fingerprint())
  end

  def sign_out(conn), do: configure_session(conn, drop: true)

  def signed_in?(session) do
    case session do
      %{@session_key => value} when is_binary(value) ->
        Plug.Crypto.secure_compare(value, fingerprint())

      _ ->
        false
    end
  end

  def on_mount(:require_admin, _params, session, socket) do
    if signed_in?(session) do
      {:cont, Phoenix.Component.assign(socket, :actor, Actor.admin())}
    else
      {:halt, Phoenix.LiveView.redirect(socket, to: ~p"/admin/login")}
    end
  end

  defp fingerprint, do: fingerprint(Application.fetch_env!(:leaderboard, :admin_passphrase))

  defp fingerprint(value) do
    key = LeaderboardWeb.Endpoint.config(:secret_key_base)
    Base.encode64(:crypto.mac(:hmac, :sha256, key, "admin:" <> value))
  end
end
