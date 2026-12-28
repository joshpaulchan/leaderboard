import Config

config :ash,
  policies: [show_policy_breakdowns?: true],
  keyset_signing_secret: "HxRMsXFbVYVegk9ppP2yY/hvwb08tRLWaGY7cH3spX0",
  disable_async?: true

# Configure your database
#
# The MIX_TEST_PARTITION environment variable can be used
# to provide built-in test partitioning in CI environment.
# Run `mix help test` for more information.
config :leaderboard, Leaderboard.Repo, pool: Ecto.Adapters.SQL.Sandbox

if System.get_env("DATABASE") == "sqlite" do
  config :leaderboard, Leaderboard.Repo,
    database: Path.expand("../.dev/test#{System.get_env("MIX_TEST_PARTITION")}.db", __DIR__)
else
  config :leaderboard, Leaderboard.Repo,
    username: "postgres",
    password: "postgres",
    hostname: "localhost",
    database: "leaderboard_test#{System.get_env("MIX_TEST_PARTITION")}",
    pool_size: System.schedulers_online() * 2
end

config :leaderboard, admin_passphrase: "test passphrase"

# We don't run a server during test. If one is required,
# you can enable the server option below.
config :leaderboard, LeaderboardWeb.Endpoint,
  http: [ip: {127, 0, 0, 1}, port: 4002],
  secret_key_base: "N7zr9O7zKxXdR9K9/URLsViV9LaIAYvGDnuCDcybZSNnlIPv0Nac2HJ3K0AMZuLT",
  server: false

# Print only warnings and errors during test
config :logger, level: :warning

# Initialize plugs at runtime for faster test compilation
config :phoenix, :plug_init_mode, :runtime

# Enable helpful, but potentially expensive runtime checks
config :phoenix_live_view,
  enable_expensive_runtime_checks: true

# Sort query params output of verified routes for robust url comparisons
config :phoenix,
  sort_verified_routes_query_params: true
