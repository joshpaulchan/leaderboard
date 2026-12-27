defmodule Leaderboard.Scoring.Game do
  @moduledoc "One board game played during an event. Every point change belongs to a game."
  use Leaderboard.Resource,
    domain: Leaderboard.Scoring,
    authorizers: [Ash.Policy.Authorizer],
    notifiers: [Ash.Notifier.PubSub]

  alias Leaderboard.Scoring.{Changes, Checks, Event, GamePlayer, PointEntry}

  on_postgres do
    postgres do
      table "games"
      repo Leaderboard.Repo

      references do
        reference :event, on_delete: :delete
      end
    end
  end

  on_sqlite do
    sqlite do
      table "games"
      repo Leaderboard.Repo

      references do
        reference :event, on_delete: :delete
      end
    end
  end

  actions do
    read :read do
      primary? true
    end

    read :for_event do
      argument :event_id, :uuid, allow_nil?: false
      filter expr(event_id == ^arg(:event_id))
      prepare build(sort: [inserted_at: :desc])
    end

    create :create do
      accept [:event_id, :name]
      argument :participant_ids, {:array, :uuid}
      change Changes.RequireOpenEvent
      change Changes.SetPlayers
    end

    update :set_players do
      require_atomic? false
      argument :participant_ids, {:array, :uuid}, allow_nil?: false
      change Changes.RequireOpenEvent
      change Changes.SetPlayers
    end

    update :finish do
      require_atomic? false
      change Changes.RequireOpenEvent
      change set_attribute(:status, :finished)
    end

    update :resume do
      require_atomic? false
      change Changes.RequireOpenEvent
      change set_attribute(:status, :open)
    end
  end

  policies do
    policy action_type(:read) do
      authorize_if always()
    end

    policy action_type([:create, :update]) do
      authorize_if Checks.Admin
      authorize_if Checks.Scorekeeper
    end
  end

  pub_sub do
    module LeaderboardWeb.Endpoint
    prefix "event"
    publish_all :create, [:event_id]
    publish_all :update, [:event_id]
  end

  attributes do
    uuid_primary_key :id

    attribute :name, :string do
      allow_nil? false
      public? true
      constraints max_length: 60
    end

    attribute :status, :atom do
      allow_nil? false
      public? true
      default :open
      constraints one_of: [:open, :finished]
    end

    timestamps type: :utc_datetime_usec
  end

  relationships do
    belongs_to :event, Event, allow_nil?: false
    has_many :game_players, GamePlayer
    has_many :entries, PointEntry
  end

  identities do
    # Lets entries reference a game together with its event.
    identity :id_and_event, [:id, :event_id]
  end
end
