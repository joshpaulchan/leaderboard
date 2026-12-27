defmodule Leaderboard.Scoring.Player do
  @moduledoc "A person who can take part in many events."
  use Leaderboard.Resource,
    domain: Leaderboard.Scoring,
    authorizers: [Ash.Policy.Authorizer]

  alias Leaderboard.Scoring.{Changes, Checks}

  on_postgres do
    postgres do
      table "players"
      repo Leaderboard.Repo
    end
  end

  on_sqlite do
    sqlite do
      table "players"
      repo Leaderboard.Repo
    end
  end

  actions do
    read :read do
      primary? true
    end

    read :by_name do
      prepare build(sort: [name: :asc])
    end

    create :create do
      accept [:name, :emoji, :color]
      change Changes.RequireFreeName
    end

    update :update do
      accept [:name, :emoji, :color]
      require_atomic? false
      change Changes.RequireFreeName
      change Changes.AnnouncePlayer
    end
  end

  policies do
    policy always() do
      authorize_if Checks.Admin
    end
  end

  attributes do
    uuid_primary_key :id

    attribute :name, :string do
      allow_nil? false
      public? true
      constraints max_length: 24
    end

    attribute :emoji, :string do
      allow_nil? false
      public? true
      default "🎲"
      constraints max_length: 16
    end

    attribute :color, :string do
      allow_nil? false
      public? true
      default "#8b5cf6"
      constraints match: ~r/\A#[0-9a-f]{6}\z/
    end

    timestamps()
  end
end
