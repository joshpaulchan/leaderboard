defmodule LeaderboardWeb.AdminEventLive do
  @moduledoc "Setting up one night: its links, its players and its look."
  use LeaderboardWeb, :live_view

  import LeaderboardWeb.Live.Helpers
  import LeaderboardWeb.Live.AdminForms

  alias Leaderboard.Scoring

  @impl true
  def mount(%{"id" => id}, _session, socket) do
    case Scoring.get_event(id, actor: socket.assigns.actor) do
      {:ok, event} ->
        if connected?(socket), do: subscribe(event)

        {:ok,
         socket
         |> assign(refreshing?: false, event_error: nil, player_error: nil, base: "")
         |> load(event)}

      {:error, _} ->
        {:ok,
         socket |> put_flash(:error, "That night doesn't exist.") |> push_navigate(to: ~p"/admin")}
    end
  end

  # Links are shown with the address this page was opened at, so they work on the same network.
  @impl true
  def handle_params(_params, uri, socket) do
    {:noreply,
     assign(
       socket,
       :base,
       uri |> URI.parse() |> Map.merge(%{path: nil, query: nil}) |> URI.to_string()
     )}
  end

  @impl true
  def handle_event("save-event", params, socket) do
    with {:ok, attrs} <- event_attrs(params),
         {:ok, event} <- Scoring.update_event(socket.assigns.event, attrs, opts(socket)) do
      {:noreply, socket |> assign(:event_error, nil) |> put_flash(:info, "Saved.") |> load(event)}
    else
      error -> {:noreply, assign(socket, event_error: message(error), event_params: params)}
    end
  end

  def handle_event("add", %{"player" => id}, socket) do
    case Scoring.add_participant(socket.assigns.event.id, id, opts(socket)) do
      {:ok, _} -> {:noreply, load(socket, socket.assigns.event)}
      error -> {:noreply, put_flash(socket, :error, message(error))}
    end
  end

  def handle_event("remove", %{"participant" => id}, socket) do
    case Scoring.remove_participant(id, opts(socket)) do
      :ok ->
        {:noreply, load(socket, socket.assigns.event)}

      error ->
        {:noreply, socket |> put_flash(:error, message(error)) |> load(socket.assigns.event)}
    end
  end

  def handle_event("delete-night", _params, socket) do
    case Scoring.delete_event(socket.assigns.event, opts(socket)) do
      :ok ->
        {:noreply,
         socket
         |> put_flash(:info, "#{socket.assigns.event.name} was deleted.")
         |> push_navigate(to: ~p"/admin")}

      error ->
        {:noreply, put_flash(socket, :error, message(error))}
    end
  end

  def handle_event("save-player", params, socket) do
    with {:ok, player} <-
           Scoring.create_player(Map.take(params, ~w(name emoji color)), opts(socket)),
         {:ok, _} <- Scoring.add_participant(socket.assigns.event.id, player.id, opts(socket)) do
      {:noreply, socket |> assign(:player_error, nil) |> load(socket.assigns.event)}
    else
      error -> {:noreply, assign(socket, :player_error, message(error))}
    end
  end

  def handle_event("reset-link", _params, socket) do
    event = Scoring.reset_scorekeeper_token!(socket.assigns.event, opts(socket))

    {:noreply,
     socket
     |> put_flash(:info, "New scoring link ready. The old one no longer works.")
     |> load(event)}
  end

  @impl true
  def handle_info(%Phoenix.Socket.Broadcast{}, socket), do: {:noreply, refresh_soon(socket)}

  def handle_info(:refresh, socket) do
    case Scoring.get_event(socket.assigns.event.id, opts(socket)) do
      {:ok, event} -> {:noreply, socket |> assign(refreshing?: false) |> load(event)}
      {:error, _} -> {:noreply, push_navigate(socket, to: ~p"/admin")}
    end
  end

  defp opts(socket), do: [actor: socket.assigns.actor]

  defp load(socket, event) do
    event = Ash.load!(event, [participants: [:player]], authorize?: false)
    here = Enum.map(event.participants, & &1.player_id)
    players = Scoring.list_players!(opts(socket))

    assign(socket,
      event: event,
      page_title: event.name,
      event_params: event_params(event),
      standings: Scoring.standings(event.id),
      in_history: event.id |> Scoring.history!() |> MapSet.new(& &1.participant_id),
      available: Enum.reject(players, &(&1.id in here)),
      player_count: length(players)
    )
  end

  @impl true
  def render(assigns) do
    ~H"""
    <Layouts.app flash={@flash} look={@event.theme} signed_in wide>
      <h1 class="display text-4xl">{@event.name}</h1>

      <section class="mt-6 grid grid-cols-1 gap-4 md:grid-cols-2">
        <.share id="board-link" title="Big screen" url={@base <> ~p"/events/#{@event.public_id}"}>
          Open this on the TV. Anyone with the link can watch.
        </.share>
        <.share
          id="score-link"
          title="Scorekeeper"
          url={@base <> ~p"/score/#{@event.scorekeeper_token}"}
        >
          Open this on your phone. Anyone with the link can change scores.
          <:extra>
            <.button
              id="reset-link"
              phx-click="reset-link"
              data-confirm="Replace the scoring link? The current one stops working right away."
            >
              Replace link
            </.button>
          </:extra>
        </.share>
      </section>

      <div class="mt-8 grid grid-cols-1 gap-8 lg:grid-cols-2">
        <section>
          <h2 class="display text-2xl">Playing tonight</h2>
          <ul id="participants" class="mt-3 flex flex-wrap gap-2">
            <li
              :for={s <- @standings}
              class="tile flex items-center gap-2 py-1.5 pr-4 pl-1.5 font-bold"
            >
              <.token emoji={s.emoji} color={s.color} size="size-9 text-lg" /> {s.name}
              <span class="score text-xl">{s.score}</span>
              <button
                :if={@event.status == :open and s.participant_id not in @in_history}
                id={"remove-#{s.participant_id}"}
                phx-click="remove"
                phx-value-participant={s.participant_id}
                class="-mr-2 grid size-9 cursor-pointer place-items-center"
                aria-label={"Remove #{s.name} from this night"}
              >
                <.icon name="hero-x-mark" class="size-5" />
              </button>
            </li>
          </ul>
          <p :if={@standings == []} class="mt-3 text-soft">Nobody yet. Add players to get going.</p>

          <p :if={@event.status == :finished} class="mt-6 text-soft">
            This night is finished. Reopen it from the scoring page to add players.
          </p>

          <div :if={@available != [] and @event.status == :open} class="mt-6">
            <h3 class="mb-2 font-bold">Add someone you know</h3>
            <ul id="available" class="flex flex-wrap gap-2">
              <li :for={p <- @available}>
                <button
                  id={"add-#{p.id}"}
                  phx-click="add"
                  phx-value-player={p.id}
                  class="tile flex cursor-pointer items-center gap-2 py-1.5 pr-4 pl-1.5 font-bold"
                >
                  <.token emoji={p.emoji} color={p.color} size="size-9 text-lg" /> {p.name}
                  <.icon name="hero-plus" class="size-5" />
                </button>
              </li>
            </ul>
          </div>

          <div :if={@event.status == :open} class="panel mt-6">
            <h3 class="display text-2xl">Add someone new</h3>
            <.player_form count={@player_count} error={@player_error} />
          </div>
        </section>

        <section class="panel self-start">
          <h2 class="display text-2xl">Night settings</h2>
          <.event_form
            id="event-form"
            params={@event_params}
            error={@event_error}
            submit="save-event"
            label="Save settings"
          />
          <.button
            id="delete-night"
            phx-click="delete-night"
            variant="danger"
            class="mt-4 w-full"
            data-confirm={"Delete #{@event.name}, with all its games and points? This can't be undone."}
          >
            Delete this night
          </.button>
        </section>
      </div>
    </Layouts.app>
    """
  end

  # Black on white whatever the theme, or phones can't read it.
  defp qr(url), do: url |> EQRCode.encode() |> EQRCode.svg(width: 200) |> Phoenix.HTML.raw()

  attr :id, :string, required: true
  attr :title, :string, required: true
  attr :url, :string, required: true
  slot :inner_block, required: true
  slot :extra

  defp share(assigns) do
    ~H"""
    <div class="panel">
      <h2 class="display text-2xl">{@title}</h2>
      <p class="mt-1 text-soft">{render_slot(@inner_block)}</p>
      <p id={@id} class="mt-3 truncate rounded-xl bg-(--well) px-3 py-2 font-mono text-sm">{@url}</p>
      <div class="mt-4 flex flex-wrap gap-3">
        <.button href={@url} target="_blank" variant="primary">Open</.button>
        <span id={"#{@id}-copy-wrap"} phx-update="ignore">
          <button id={"#{@id}-copy"} class="btn" phx-hook="Copy" data-copy-from={"##{@id}"}>Copy link</button>
        </span>
        <.button id={"#{@id}-qr-button"} phx-click={JS.toggle(to: "##{@id}-qr")}>QR code</.button>
        {render_slot(@extra)}
      </div>
      <div id={"#{@id}-qr"} class="mt-4 w-fit rounded-xl bg-white p-3" style="display: none">
        {qr(@url)}
      </div>
    </div>
    """
  end
end
