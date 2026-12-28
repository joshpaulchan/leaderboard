defmodule Leaderboard.Resource do
  @moduledoc "An `Ash.Resource` stored in the database this build uses. Takes the same options."

  defmacro __using__(opts) do
    opts = Keyword.put(opts, :data_layer, Leaderboard.Database.data_layer())

    quote do
      use Ash.Resource, unquote(opts)
      import Leaderboard.Database, only: [on_postgres: 1, on_sqlite: 1]
    end
  end
end
