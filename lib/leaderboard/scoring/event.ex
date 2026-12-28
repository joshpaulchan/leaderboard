defmodule Leaderboard.Scoring.Event do
  @moduledoc "One night of games, with its own people, points and links."
  use Leaderboard.Resource,
    domain: Leaderboard.Scoring,
    authorizers: [Ash.Policy.Authorizer],
    notifiers: [Ash.Notifier.PubSub]

  alias Leaderboard.Scoring.{Changes, Checks, Token}

  @themes [:neon, :tabletop, :sunset]
  def themes, do: @themes

  on_postgres do
    postgres do
      table "events"
      repo Leaderboard.Repo
      # The default is filled in by the resource, not the database.
      migration_defaults quick_points: "nil"
    end
  end

  on_sqlite do
    sqlite do
      table "events"
      repo Leaderboard.Repo
    end
  end

  actions do
    read :read do
      primary? true
    end

    read :recent do
      prepare build(sort: [date: :desc, inserted_at: :desc], limit: 50)
    end

    read :by_public_id do
      get_by :public_id
      prepare build(deselect: [:scorekeeper_token])
    end

    read :by_token do
      get_by :scorekeeper_token
    end

    create :create do
      accept [:name, :date, :theme, :quick_points]
    end

    update :update do
      accept [:name, :date, :theme, :quick_points]
      require_atomic? false
    end

    update :reset_scorekeeper_token do
      require_atomic? false

      change fn changeset, _ ->
        Ash.Changeset.force_change_attribute(changeset, :scorekeeper_token, Token.secret())
      end
    end

    # Takes the night's games and points with it.
    destroy :destroy do
      primary? true
      require_atomic? false
    end

    update :finish do
      require_atomic? false
      argument :accept_tie, :boolean, default: false, allow_nil?: false
      change Changes.RequireOpenEvent
      change Changes.FinishEvent
    end

    update :reopen do
      require_atomic? false
      change set_attribute(:status, :open)
    end
  end

  policies do
    policy action([:recent, :create, :update, :destroy, :reset_scorekeeper_token]) do
      authorize_if Checks.Admin
    end

    policy action([:finish, :reopen]) do
      authorize_if Checks.Admin
      authorize_if Checks.Scorekeeper
    end

    # Knowing the random link is what grants access.
    policy action([:by_public_id, :by_token]) do
      authorize_if always()
    end

    policy action(:read) do
      authorize_if Checks.Admin
    end
  end

  pub_sub do
    module LeaderboardWeb.Endpoint
    prefix "event"
    publish_all :update, [:id]
    publish_all :destroy, [:id]
  end

  validations do
    validate Leaderboard.Scoring.Validations.QuickPoints, on: [:create, :update]
  end

  attributes do
    uuid_primary_key :id

    attribute :name, :string do
      allow_nil? false
      public? true
      constraints max_length: 60
    end

    attribute :date, :date do
      allow_nil? false
      public? true
      default &Date.utc_today/0
    end

    attribute :theme, :atom do
      allow_nil? false
      public? true
      default :neon
      constraints one_of: @themes
    end

    attribute :quick_points, {:array, :integer} do
      allow_nil? false
      public? true
      default [-1, 1]
      constraints items: [min: -1_000_000, max: 1_000_000]
    end

    attribute :status, :atom do
      allow_nil? false
      public? true
      default :open
      constraints one_of: [:open, :finished]
    end

    attribute :public_id, :string do
      allow_nil? false
      public? true
      writable? false
      default &Token.public_id/0
    end

    attribute :scorekeeper_token, :string do
      allow_nil? false
      sensitive? true
      default &Token.secret/0
    end

    timestamps()
  end

  relationships do
    has_many :participants, Leaderboard.Scoring.Participant
    has_many :games, Leaderboard.Scoring.Game
  end

  identities do
    identity :public_id, [:public_id]
    identity :scorekeeper_token, [:scorekeeper_token]
  end
end
