defmodule Leaderboard.Scoring do
  @moduledoc """
  Everything the app can do with events, people, games and points. The screens call only
  these functions, and pass who is asking as `actor:` (see `Leaderboard.Scoring.Actor`).
  """
  use Ash.Domain, otp_app: :leaderboard

  alias Leaderboard.Scoring.{Event, Game, GamePlayer, Participant, Player, PointEntry, Standings}

  resources do
    resource Event do
      define :create_event, action: :create
      define :update_event, action: :update
      define :list_events, action: :recent
      define :get_event, action: :read, get_by: [:id]
      define :get_event_by_public_id, action: :by_public_id, args: [:public_id]
      define :get_event_by_token, action: :by_token, args: [:scorekeeper_token]
      define :reset_scorekeeper_token
      define :finish_event, action: :finish
      define :reopen_event, action: :reopen
      define :delete_event, action: :destroy
    end

    resource Player do
      define :create_player, action: :create
      define :update_player, action: :update
      define :list_players, action: :by_name
    end

    resource Participant do
      define :add_participant, action: :create, args: [:event_id, :player_id]
      define :remove_participant, action: :destroy, get_by: [:id]
    end

    resource Game do
      define :list_games, action: :for_event, args: [:event_id]
      define :create_game, action: :create, args: [:event_id, :name]
      define :set_game_players, action: :set_players, args: [:participant_ids]
      define :finish_game, action: :finish
      define :resume_game, action: :resume
    end

    resource GamePlayer

    resource PointEntry do
      define :record_points, action: :record, args: [:game_id, :participant_id, :points]
      define :undo, args: [:entry_id]
      define :correct, args: [:entry_id, :points]
      define :history, args: [:event_id]
    end
  end

  @doc "The event's standings, best first."
  defdelegate standings(event_id), to: Standings, as: :for_event

  @doc "Everyone in first place."
  defdelegate leaders(standings), to: Standings
end
