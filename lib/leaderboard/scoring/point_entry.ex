defmodule Leaderboard.Scoring.PointEntry do
  @moduledoc """
  One point change. Entries are only ever added: undoing one adds its opposite, and
  correcting one undoes it and adds the right amount.
  """
  use Leaderboard.Resource,
    domain: Leaderboard.Scoring,
    authorizers: [Ash.Policy.Authorizer],
    notifiers: [Ash.Notifier.PubSub]

  alias Leaderboard.Scoring.{Changes, Checks, CorrectEntry, Event, Game, Participant}

  on_postgres do
    postgres do
      table "point_entries"
      repo Leaderboard.Repo

      references do
        reference :event, on_delete: :delete
        reference :game, on_delete: :delete, match_with: [event_id: :event_id]
        reference :participant, on_delete: :delete, match_with: [event_id: :event_id]
        reference :reverses, on_delete: :delete
      end

      check_constraints do
        check_constraint :points, "points_not_zero", check: "points <> 0"

        check_constraint :reverses_id, "only_reversals_reverse",
          check: "(kind = 'reversal') = (reverses_id is not null)"
      end

      custom_indexes do
        index [:event_id, :inserted_at]
        index [:participant_id]
      end
    end
  end

  # The migration was edited by hand to add the same rules as Postgres.
  on_sqlite do
    sqlite do
      table "point_entries"
      repo Leaderboard.Repo

      references do
        reference :event, on_delete: :delete
        reference :game, on_delete: :delete
        reference :participant, on_delete: :delete
        reference :reverses, on_delete: :delete
      end

      custom_indexes do
        index [:event_id, :inserted_at]
        index [:participant_id]
      end
    end
  end

  actions do
    read :read do
      primary? true
    end

    read :history do
      argument :event_id, :uuid, allow_nil?: false
      filter expr(event_id == ^arg(:event_id))
      prepare build(sort: [inserted_at: :desc, id: :desc], load: [:undone?])
    end

    create :record do
      accept [:game_id, :participant_id, :points, :reason, :request_id]

      validate compare(:points, greater_than: 0) do
        where compare(:points, greater_than_or_equal_to: 0)
        message "must not be zero"
      end

      change Changes.RequireOpenEvent
      change Changes.RecordEntry
    end

    create :undo do
      accept []
      argument :entry_id, :uuid, allow_nil?: false
      change Changes.RequireOpenEvent
      change Changes.ReverseEntry
    end

    action :correct, :struct do
      constraints instance_of: __MODULE__
      transaction? true
      argument :entry_id, :uuid, allow_nil?: false
      argument :points, :integer, allow_nil?: false
      run CorrectEntry
    end
  end

  policies do
    # Reading history needs only the event's id, which the public pages never show.
    policy action(:history) do
      authorize_if always()
    end

    policy action(:read) do
      authorize_if always()
    end

    policy action([:record, :undo, :correct]) do
      authorize_if Checks.Admin
      authorize_if Checks.Scorekeeper
    end
  end

  pub_sub do
    module LeaderboardWeb.Endpoint
    prefix "event"
    publish_all :create, [:event_id]
  end

  attributes do
    uuid_primary_key :id

    attribute :points, :integer do
      allow_nil? false
      public? true
      constraints min: -1_000_000, max: 1_000_000
    end

    attribute :reason, :string do
      public? true
      constraints max_length: 120
    end

    attribute :kind, :atom do
      allow_nil? false
      public? true
      default :score
      constraints one_of: [:score, :reversal]
    end

    attribute :request_id, :uuid do
      allow_nil? false
      default &Ash.UUID.generate/0
    end

    create_timestamp :inserted_at, type: :utc_datetime_usec
  end

  relationships do
    belongs_to :event, Event, allow_nil?: false
    belongs_to :game, Game, allow_nil?: false
    belongs_to :participant, Participant, allow_nil?: false
    belongs_to :reverses, __MODULE__
    has_one :reversal, __MODULE__, destination_attribute: :reverses_id
  end

  calculations do
    calculate :undone?, :boolean, expr(exists(reversal, true))
  end

  identities do
    identity :one_reversal_per_entry, [:reverses_id], message: "has already been undone"
    identity :one_entry_per_request, [:request_id]
  end
end
