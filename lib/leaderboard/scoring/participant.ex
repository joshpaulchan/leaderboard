defmodule Leaderboard.Scoring.Participant do
  @moduledoc "A player's place in one event. Their score is the sum of their entries."
  use Leaderboard.Resource,
    domain: Leaderboard.Scoring,
    authorizers: [Ash.Policy.Authorizer],
    notifiers: [Ash.Notifier.PubSub]

  alias Leaderboard.Scoring.{Changes, Checks, Event, Player, PointEntry}

  on_postgres do
    postgres do
      table "participants"
      repo Leaderboard.Repo

      references do
        reference :event, on_delete: :delete
        reference :player, on_delete: :restrict
      end
    end
  end

  on_sqlite do
    sqlite do
      table "participants"
      repo Leaderboard.Repo

      references do
        reference :event, on_delete: :delete
        reference :player, on_delete: :restrict
      end
    end
  end

  actions do
    read :read do
      primary? true
    end

    create :create do
      accept [:event_id, :player_id]
      change Changes.RequireOpenEvent
    end

    # For someone added by mistake. Anyone with history stays, or that history would vanish.
    destroy :destroy do
      primary? true
      require_atomic? false
      change Changes.RequireOpenEvent
      change Changes.RequireNoEntries
    end
  end

  policies do
    policy always() do
      authorize_if Checks.Admin
    end
  end

  pub_sub do
    module LeaderboardWeb.Endpoint
    prefix "event"
    publish_all :create, [:event_id]
    publish_all :destroy, [:event_id]
  end

  attributes do
    uuid_primary_key :id
    timestamps()
  end

  relationships do
    belongs_to :event, Event, allow_nil?: false
    belongs_to :player, Player, allow_nil?: false
    has_many :entries, PointEntry
  end

  aggregates do
    sum :score, :entries, :points, default: 0
  end

  identities do
    identity :one_place_per_event, [:event_id, :player_id], message: "is already in this event"
    # Lets entries reference a participant together with their event.
    identity :id_and_event, [:id, :event_id]
  end
end
