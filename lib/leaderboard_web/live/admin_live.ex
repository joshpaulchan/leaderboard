defmodule LeaderboardWeb.AdminLive do
  @moduledoc "The host's start page: every night, and everyone who plays."
  use LeaderboardWeb, :live_view

  import LeaderboardWeb.Live.AdminForms

  alias Leaderboard.Scoring

  @impl true
  def mount(_params, _session, socket) do
    {:ok,
     socket
     |> assign(
       page_title: "Your nights",
       today: today(socket),
       event_error: nil,
       player_error: nil,
       editing: nil
     )
     |> load()}
  end

  # The browser says what day it is there. The first, static render doesn't know yet.
  defp today(socket) do
    with %{"today" => today} when is_binary(today) <- get_connect_params(socket),
         {:ok, date} <- Date.from_iso8601(today) do
      date
    else
      _ -> Date.utc_today()
    end
  end

  @impl true
  def handle_event("create-event", params, socket) do
    with {:ok, attrs} <- event_attrs(params),
         {:ok, event} <- Scoring.create_event(attrs, actor: socket.assigns.actor) do
      {:noreply, push_navigate(socket, to: ~p"/admin/events/#{event.id}")}
    else
      error -> {:noreply, assign(socket, event_error: message(error), event_params: params)}
    end
  end

  def handle_event("edit-player", %{"player" => id}, socket),
    do:
      {:noreply,
       assign(socket,
         editing: Enum.find(socket.assigns.players, &(&1.id == id)),
         player_error: nil
       )}

  def handle_event("cancel-player", _params, socket),
    do: {:noreply, assign(socket, editing: nil, player_error: nil)}

  def handle_event("save-player", params, socket) do
    actor = [actor: socket.assigns.actor]
    attrs = Map.take(params, ~w(name emoji color))

    result =
      case socket.assigns.editing do
        nil -> Scoring.create_player(attrs, actor)
        player -> Scoring.update_player(player, attrs, actor)
      end

    case result do
      {:ok, _} -> {:noreply, socket |> assign(editing: nil, player_error: nil) |> load()}
      error -> {:noreply, assign(socket, :player_error, message(error))}
    end
  end

  defp load(socket) do
    actor = [actor: socket.assigns.actor]

    assign(socket,
      events: Scoring.list_events!(actor),
      players: Scoring.list_players!(actor),
      event_params: %{"date" => Date.to_iso8601(socket.assigns.today)}
    )
  end

  @impl true
  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash} signed_in wide>
      <div class="grid grid-cols-1 gap-8 lg:grid-cols-2">
        <section>
          <h1 class="display text-4xl">Your nights</h1>
          <ul id="events" class="mt-4 space-y-3">
            <li :for={e <- @events}>
              <.link
                navigate={~p"/admin/events/#{e.id}"}
                class="tile flex items-center justify-between gap-3 p-4"
              >
                <span class="min-w-0">
                  <span class="display block truncate text-xl">{e.name}</span>
                  <span class="text-sm text-soft">{Calendar.strftime(e.date, "%b %-d, %Y")}</span>
                </span>
                <span class="font-bold">{if(e.status == :open, do: "Open", else: "Finished")}</span>
              </.link>
            </li>
          </ul>
          <p :if={@events == []} class="mt-4 text-soft">No nights yet. Create your first one here.</p>

          <div class="panel mt-6">
            <h2 class="display text-2xl">New night</h2>
            <.event_form
              id="event-form"
              params={@event_params}
              error={@event_error}
              submit="create-event"
              label="Create night"
            />
          </div>
        </section>

        <section>
          <h2 class="display text-4xl">Players</h2>
          <ul id="players" class="mt-4 flex flex-wrap gap-2">
            <li :for={p <- @players}>
              <button
                phx-click="edit-player"
                phx-value-player={p.id}
                class="tile flex cursor-pointer items-center gap-2 py-1.5 pr-4 pl-1.5 font-bold"
                aria-label={"Edit #{p.name}"}
              >
                <.token emoji={p.emoji} color={p.color} size="size-9 text-lg" /> {p.name}
              </button>
            </li>
          </ul>
          <p :if={@players == []} class="mt-4 text-soft">
            Add everyone who plays. You can reuse them every night.
          </p>

          <div class="panel mt-6">
            <h2 class="display text-2xl">
              {if(@editing, do: "Edit #{@editing.name}", else: "New player")}
            </h2>
            <.player_form player={@editing} count={length(@players)} error={@player_error} />
          </div>
        </section>
      </div>
    </Layouts.app>
    """
  end
end
