# SQLite lets one writer in at a time, so its tests take turns.
if Leaderboard.Database.name() == :sqlite, do: ExUnit.configure(max_cases: 1)

ExUnit.start()
Ecto.Adapters.SQL.Sandbox.mode(Leaderboard.Repo, :manual)
