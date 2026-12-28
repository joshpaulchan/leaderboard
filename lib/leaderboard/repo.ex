defmodule Leaderboard.Repo do
  import Leaderboard.Database

  on_postgres do
    use AshPostgres.Repo, otp_app: :leaderboard

    @impl true
    def installed_extensions, do: ["ash-functions"]

    # Don't open unnecessary transactions.
    @impl true
    def prefer_transaction?, do: false

    @impl true
    def min_pg_version, do: %Version{major: 18, minor: 0, patch: 0}
  end

  on_sqlite do
    use AshSqlite.Repo, otp_app: :leaderboard

    # A change with several steps happens completely or not at all, and one at a time.
    @impl true
    def write_transactions?, do: true

    @impl true
    def min_sqlite_version, do: %Version{major: 3, minor: 45, patch: 0}
  end
end
