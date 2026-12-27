defmodule LeaderboardWeb.LoginThrottle do
  @moduledoc """
  Limits wrong admin passphrases to five a minute.

  The limit is shared by everyone rather than kept per address: behind a proxy the address
  is not reliable. Someone could use it to hold up a new sign-in, but not to end a session
  that is already signed in.
  """
  use Agent

  @max 5
  @window_ms 60_000

  def start_link(opts) do
    Agent.start_link(fn -> [] end, name: Keyword.get(opts, :name, __MODULE__))
  end

  @doc "Whether another attempt may be made now."
  def allow?(name \\ __MODULE__), do: length(recent(name)) < @max

  def record_failure(name \\ __MODULE__),
    do: Agent.update(name, &[now() | Enum.take(&1, @max)])

  def reset(name \\ __MODULE__), do: Agent.update(name, fn _ -> [] end)

  defp recent(name) do
    cutoff = now() - @window_ms
    Agent.get(name, &Enum.filter(&1, fn at -> at > cutoff end))
  end

  defp now, do: System.monotonic_time(:millisecond)
end
