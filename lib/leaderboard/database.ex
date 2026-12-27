defmodule Leaderboard.Database do
  @moduledoc """
  The database this build of the app uses: Postgres or SQLite.

  Ash fixes a resource's data layer when it compiles, so the choice is made then, by the
  `DATABASE` environment variable (see `config/config.exs`). The container image holds a build
  for each. Everything that differs between the two is here, in `Leaderboard.Repo`, or in a
  resource's `on_postgres` and `on_sqlite` blocks.
  """

  @name Application.compile_env!(:leaderboard, :database)

  @data_layer if @name == :postgres, do: AshPostgres.DataLayer, else: AshSqlite.DataLayer

  @doc "`:postgres` or `:sqlite`."
  def name, do: @name

  @doc "Keeps the block only in the Postgres build."
  defmacro on_postgres(do: block), do: if(@name == :postgres, do: block)

  @doc "Keeps the block only in the SQLite build."
  defmacro on_sqlite(do: block), do: if(@name == :sqlite, do: block)

  @doc "The Ash data layer for this build."
  def data_layer, do: @data_layer

  # SQLite lets one writer in at a time, and a write takes that turn when its transaction begins
  # (`write_transactions?/0` in the repo). Reading inside the transaction is already enough.
  case @name do
    :postgres ->
      @doc "Makes the query lock its rows until the transaction ends."
      def lock_rows(query), do: Ash.Query.lock(query, :for_update)

      @doc "Waits until no other transaction holds this number, then holds it to the end of this one."
      def take_turn(number) do
        Leaderboard.Repo.query!("select pg_advisory_xact_lock($1)", [number])
        :ok
      end

    :sqlite ->
      def lock_rows(query), do: query
      def take_turn(_number), do: :ok
  end
end
