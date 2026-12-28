defmodule Leaderboard.Scoring.GamePlayer do
  @moduledoc """
  Records that a participant played a game, so "played and got nothing" differs from
  "sat out". Written only by the game and point entry actions.
  """
  use Leaderboard.Resource,
    domain: Leaderboard.Scoring,
    authorizers: [Ash.Policy.Authorizer]

  alias Leaderboard.Scoring.{Event, Game, Participant}

  on_postgres do
    postgres do
      table "game_players"
      repo Leaderboard.Repo

      references do
        reference :event, on_delete: :delete
        reference :game, on_delete: :delete, match_with: [event_id: :event_id]
        reference :participant, on_delete: :delete, match_with: [event_id: :event_id]
      end
    end
  end

  # The migration was edited by hand to add the same rules as Postgres.
  on_sqlite do
    sqlite do
      table "game_players"
      repo Leaderboard.Repo

      references do
        reference :event, on_delete: :delete
        reference :game, on_delete: :delete
        reference :participant, on_delete: :delete
      end
    end
  end

  actions do
    read :read do
      primary? true
    end

    create :create do
      accept [:event_id, :game_id, :participant_id]
      upsert? true
      upsert_identity :once_per_game
      upsert_fields [:participant_id]
    end

    destroy :destroy do
      primary? true
    end
  end

  policies do
    policy action_type(:read) do
      authorize_if always()
    end

    policy action_type([:create, :destroy]) do
      forbid_if always()
    end
  end

  attributes do
    uuid_primary_key :id
  end

  relationships do
    belongs_to :event, Event, allow_nil?: false
    belongs_to :game, Game, allow_nil?: false
    belongs_to :participant, Participant, allow_nil?: false
  end

  identities do
    identity :once_per_game, [:game_id, :participant_id]
  end

  @doc "Notes that the participant played the game. Safe to repeat."
  def mark_played!(game_id, participant_id, event_id) do
    __MODULE__
    |> Ash.Changeset.for_create(
      :create,
      %{game_id: game_id, participant_id: participant_id, event_id: event_id},
      authorize?: false
    )
    |> Ash.create!()
  end
end
