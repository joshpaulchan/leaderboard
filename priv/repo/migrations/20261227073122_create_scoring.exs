defmodule Leaderboard.Repo.Migrations.CreateScoring do
  @moduledoc """
  Creates the scoring tables.

  Generated, then edited by hand: the generator can't express the checks on points and kind, or
  the `with: [event_id: :event_id]` references that keep an entry's game and participant in the
  same event. Keep them if a table is ever rebuilt.
  """

  use Ecto.Migration

  def up do
    create table(:point_entries, primary_key: false) do
      add :reverses_id,
          references(:point_entries,
            column: :id,
            name: "point_entries_reverses_id_fkey",
            type: :uuid,
            on_delete: :delete_all
          )

      add :participant_id,
          references(:participants,
            column: :id,
            name: "point_entries_participant_id_fkey",
            with: [event_id: :event_id],
            type: :uuid,
            on_delete: :delete_all
          ),
          null: false

      add :game_id,
          references(:games,
            column: :id,
            name: "point_entries_game_id_fkey",
            with: [event_id: :event_id],
            type: :uuid,
            on_delete: :delete_all
          ),
          null: false

      add :event_id,
          references(:events,
            column: :id,
            name: "point_entries_event_id_fkey",
            type: :uuid,
            on_delete: :delete_all
          ),
          null: false

      add :inserted_at, :utc_datetime_usec, null: false
      add :request_id, :uuid, null: false

      add :kind, :text, null: false

      add :reason, :text

      add :points, :bigint, null: false

      add :id, :uuid, null: false, primary_key: true
    end

    create table(:players, primary_key: false) do
      add :updated_at, :utc_datetime_usec, null: false
      add :inserted_at, :utc_datetime_usec, null: false
      add :color, :text, null: false
      add :emoji, :text, null: false
      add :name, :text, null: false
      add :id, :uuid, null: false, primary_key: true
    end

    create table(:participants, primary_key: false) do
      add :player_id,
          references(:players,
            column: :id,
            name: "participants_player_id_fkey",
            type: :uuid,
            on_delete: :restrict
          ),
          null: false

      add :event_id,
          references(:events,
            column: :id,
            name: "participants_event_id_fkey",
            type: :uuid,
            on_delete: :delete_all
          ),
          null: false

      add :updated_at, :utc_datetime_usec, null: false
      add :inserted_at, :utc_datetime_usec, null: false
      add :id, :uuid, null: false, primary_key: true
    end

    create table(:games, primary_key: false) do
      add :event_id,
          references(:events,
            column: :id,
            name: "games_event_id_fkey",
            type: :uuid,
            on_delete: :delete_all
          ),
          null: false

      add :updated_at, :utc_datetime_usec, null: false
      add :inserted_at, :utc_datetime_usec, null: false
      add :status, :text, null: false
      add :name, :text, null: false
      add :id, :uuid, null: false, primary_key: true
    end

    create table(:game_players, primary_key: false) do
      add :participant_id,
          references(:participants,
            column: :id,
            name: "game_players_participant_id_fkey",
            with: [event_id: :event_id],
            type: :uuid,
            on_delete: :delete_all
          ),
          null: false

      add :game_id,
          references(:games,
            column: :id,
            name: "game_players_game_id_fkey",
            with: [event_id: :event_id],
            type: :uuid,
            on_delete: :delete_all
          ),
          null: false

      add :event_id,
          references(:events,
            column: :id,
            name: "game_players_event_id_fkey",
            type: :uuid,
            on_delete: :delete_all
          ),
          null: false

      add :id, :uuid, null: false, primary_key: true
    end

    create table(:events, primary_key: false) do
      add :updated_at, :utc_datetime_usec, null: false
      add :inserted_at, :utc_datetime_usec, null: false
      add :scorekeeper_token, :text, null: false
      add :public_id, :text, null: false
      add :status, :text, null: false
      add :quick_points, {:array, :bigint}, null: false
      add :theme, :text, null: false
      add :date, :date, null: false
      add :name, :text, null: false
      add :id, :uuid, null: false, primary_key: true
    end

    create constraint(:point_entries, :points_not_zero, check: "points <> 0")

    create constraint(:point_entries, :only_reversals_reverse,
             check: "(kind = 'reversal') = (reverses_id is not null)"
           )

    create index(:point_entries, ["participant_id"])

    create index(:point_entries, ["event_id", "inserted_at"])

    create unique_index(:point_entries, [:request_id],
             name: "point_entries_one_entry_per_request_index"
           )

    create unique_index(:point_entries, [:reverses_id],
             name: "point_entries_one_reversal_per_entry_index"
           )

    create unique_index(:participants, [:id, :event_id], name: "participants_id_and_event_index")

    create unique_index(:participants, [:event_id, :player_id],
             name: "participants_one_place_per_event_index"
           )

    create unique_index(:games, [:id, :event_id], name: "games_id_and_event_index")

    create unique_index(:game_players, [:game_id, :participant_id],
             name: "game_players_once_per_game_index"
           )

    create unique_index(:events, [:public_id], name: "events_public_id_index")

    create unique_index(:events, [:scorekeeper_token], name: "events_scorekeeper_token_index")
  end

  def down do
    for table <- [:point_entries, :game_players, :games, :participants, :players, :events],
        do: drop(table(table))
  end
end
