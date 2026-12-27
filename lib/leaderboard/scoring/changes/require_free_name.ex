defmodule Leaderboard.Scoring.Changes.RequireFreeName do
  @moduledoc "Refuses a name another player has, ignoring case, so two rows are never confused."
  use Ash.Resource.Change

  alias Leaderboard.Repo
  alias Leaderboard.Scoring.Player

  # Any fixed number that nothing else locks.
  @names_lock 7_201_946

  @impl true
  def change(changeset, _opts, _context) do
    Ash.Changeset.before_action(changeset, fn changeset ->
      name = Ash.Changeset.get_attribute(changeset, :name)

      if Ash.Changeset.changing_attribute?(changeset, :name) and taken?(name, changeset.data.id),
        do:
          Ash.Changeset.add_error(changeset,
            message: "there is already a player called #{name}; try adding an initial"
          ),
        else: changeset
    end)
  end

  # Names are saved one at a time, so two people adding the same one can't both succeed.
  # Compared here because how Postgres ignores case depends on the database's locale.
  defp taken?(name, id) do
    Repo.query!("select pg_advisory_xact_lock($1)", [@names_lock])

    Player
    |> Ash.read!(authorize?: false)
    |> Enum.any?(&(&1.id != id and String.downcase(&1.name) == String.downcase(name)))
  end
end
