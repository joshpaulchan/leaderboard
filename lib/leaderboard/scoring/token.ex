defmodule Leaderboard.Scoring.Token do
  @moduledoc "Unguessable values for links."

  @doc "Short enough to read off a TV address bar, still 96 random bits."
  def public_id, do: random(12)

  def secret, do: random(32)

  defp random(bytes),
    do: bytes |> :crypto.strong_rand_bytes() |> Base.url_encode64(padding: false)
end
