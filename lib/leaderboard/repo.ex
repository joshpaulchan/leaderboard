defmodule Leaderboard.Repo do
  use AshSqlite.Repo, otp_app: :leaderboard

  # A change with several steps happens completely or not at all, and one at a time.
  @impl true
  def write_transactions?, do: true

  @impl true
  def min_sqlite_version, do: %Version{major: 3, minor: 45, patch: 0}
end
