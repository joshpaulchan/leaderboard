defmodule LeaderboardWeb.ScoreLive do
  @moduledoc "The scorekeeper's phone. Whoever holds the link can score this one event."
  use LeaderboardWeb, :live_view

  import LeaderboardWeb.Live.Helpers

  alias Leaderboard.Scoring
  alias Leaderboard.Scoring.Actor

  @impl true
  def mount(%{"token" => token}, _session, socket) do
    case Scoring.get_event_by_token(token) do
      {:ok, event} ->
        if connected?(socket), do: subscribe(event)

        {:ok,
         socket
         |> assign(
           # Functions, because crash reports print this state and the token is a secret.
           find_event: fn -> Scoring.get_event_by_token(token) end,
           path: fn game_id -> ~p"/score/#{token}?#{[game: game_id]}" end,
           actor: Actor.scorekeeper(event),
           refreshing?: false,
           sheet: nil,
           game_id: nil,
           request_id: Ecto.UUID.generate()
         )
         |> load(event)
         |> pick_latest_game()}

      {:error, _} ->
        {:ok, leave(socket)}
    end
  end

  # The game is kept in the address, so a phone that reconnects is still on it.
  @impl true
  def handle_params(params, _uri, socket) do
    if Enum.any?(socket.assigns.games, &(&1.id == params["game"])),
      do: {:noreply, assign(socket, :game_id, params["game"])},
      else: {:noreply, socket}
  end

  # ---- Scoring

  @impl true
  def handle_event(
        "score",
        %{"participant" => id, "points" => points, "request" => request},
        socket
      ) do
    socket =
      socket.assigns.game_id
      |> Scoring.record_points(
        id,
        points,
        %{request_id: tap_id(request, id, points)},
        opts(socket)
      )
      |> done(socket)

    # Until a tap is answered, tapping the same button again repeats it and counts once.
    # Other buttons have their own ids, so quick taps on several players all count.
    {:noreply, assign(socket, :request_id, Ecto.UUID.generate())}
  end

  def handle_event("custom", %{"participant" => id} = params, socket) do
    with {:ok, points} <- amount(params),
         {:ok, _} <-
           Scoring.record_points(
             socket.assigns.game_id,
             id,
             points,
             %{reason: params["reason"], request_id: params["request"]},
             opts(socket)
           ) do
      {:noreply, close(socket)}
    else
      error -> {:noreply, sheet_error(socket, error)}
    end
  end

  def handle_event("undo", %{"entry" => id}, socket),
    do: {:noreply, id |> Scoring.undo(opts(socket)) |> done(socket)}

  def handle_event("correct", %{"entry" => id} = params, socket) do
    with {:ok, points} <- amount(params),
         {:ok, _} <- Scoring.correct(id, points, opts(socket)) do
      {:noreply, close(socket)}
    else
      error -> {:noreply, sheet_error(socket, error)}
    end
  end

  # ---- Games

  def handle_event("pick-game", %{"game" => id}, socket) do
    if Enum.any?(socket.assigns.games, &(&1.id == id)),
      do: {:noreply, socket |> close() |> show_game(id)},
      else: {:noreply, socket}
  end

  def handle_event("save-game", params, socket) do
    players = Map.get(params, "players", [])

    result =
      case {players, socket.assigns.sheet} do
        {[], _} ->
          {:error, "Pick at least one player"}

        {_, %{kind: :players, game: game}} ->
          Scoring.set_game_players(game, players, opts(socket))

        _ ->
          with {:ok, game} <-
                 Scoring.create_game(
                   socket.assigns.event.id,
                   params["name"],
                   %{participant_ids: players},
                   opts(socket)
                 ) do
            end_previous(socket, params)
            {:ok, game}
          end
      end

    case result do
      {:ok, game} -> {:noreply, socket |> close() |> show_game(game.id)}
      error -> {:noreply, sheet_error(socket, error)}
    end
  end

  # The button says what it wants, so tapping it twice doesn't undo it.
  def handle_event("end-game", %{"game" => id}, socket), do: change_game(id, :open, socket)
  def handle_event("resume-game", %{"game" => id}, socket), do: change_game(id, :finished, socket)

  # ---- The night

  def handle_event("finish", params, socket) do
    accept_tie? = params["accept_tie"] == "true"

    case Scoring.finish_event(socket.assigns.event, %{accept_tie: accept_tie?}, opts(socket)) do
      {:ok, _} -> {:noreply, close(socket)}
      # Someone may have drawn level since the sheet opened: reload so it offers the tie choices.
      error -> {:noreply, socket |> reload() |> sheet_error(error)}
    end
  end

  def handle_event("reopen", _params, socket),
    do: {:noreply, socket.assigns.event |> Scoring.reopen_event(opts(socket)) |> done(socket)}

  # ---- Sheets

  def handle_event("open", %{"sheet" => kind} = params, socket),
    do: {:noreply, assign(socket, :sheet, sheet(kind, params, socket.assigns))}

  def handle_event("close", _params, socket), do: {:noreply, assign(socket, :sheet, nil)}

  # Nothing on the page sends anything else.
  def handle_event(_event, _params, socket), do: {:noreply, socket}

  @impl true
  def handle_info(%Phoenix.Socket.Broadcast{}, socket), do: {:noreply, refresh_soon(socket)}

  def handle_info(:refresh, socket),
    do: {:noreply, socket |> assign(refreshing?: false) |> reload()}

  # ---- State

  defp opts(socket), do: [actor: socket.assigns.actor]

  defp load(socket, event) do
    assign(socket,
      event: event,
      page_title: "Score · #{event.name}",
      standings: Scoring.standings(event.id),
      games: Scoring.list_games!(event.id, load: [:game_players]),
      history: event.id |> Scoring.history!() |> Enum.filter(&(&1.kind == :score))
    )
  end

  # Looking the event up by its token again also notices a replaced link.
  defp reload(socket) do
    case socket.assigns.find_event.() do
      {:ok, event} -> load(socket, event)
      {:error, _} -> leave(socket)
    end
  end

  defp leave(socket) do
    socket
    |> put_flash(:error, "That scoring link doesn't work. Ask the host for the current one.")
    |> redirect(to: ~p"/")
  end

  defp pick_latest_game(socket) do
    open = Enum.find(socket.assigns.games, &(&1.status == :open))
    assign(socket, :game_id, open && open.id)
  end

  defp show_game(socket, id) do
    socket |> assign(:game_id, id) |> push_patch(to: socket.assigns.path.(id), replace: true)
  end

  defp tap_id(request, participant_id, points) do
    <<id::binary-size(16), _::binary>> =
      :crypto.hash(:sha256, "#{request}/#{participant_id}/#{points}")

    Ecto.UUID.load!(id)
  end

  defp done({:ok, _}, socket), do: reload(socket)
  defp done(error, socket), do: socket |> put_flash(:error, text(error)) |> reload()

  defp close(socket),
    do: socket |> assign(sheet: nil, request_id: Ecto.UUID.generate()) |> reload()

  defp sheet_error(%{assigns: %{sheet: nil}} = socket, error),
    do: put_flash(socket, :error, text(error))

  defp sheet_error(socket, error),
    do: assign(socket, :sheet, Map.put(socket.assigns.sheet, :error, text(error)))

  defp text({:error, message}) when is_binary(message), do: message
  defp text({:error, error}), do: error_message(error)

  defp amount(%{"amount" => amount} = params) do
    case Integer.parse(String.trim(amount)) do
      {n, ""} when n != 0 -> {:ok, if(params["direction"] == "take", do: -abs(n), else: n)}
      _ -> {:error, "Enter a whole number that isn't zero"}
    end
  end

  defp amount(_params), do: {:error, "Enter a whole number that isn't zero"}

  defp sheet("custom", %{"participant" => id}, assigns),
    do: with_person(:custom, id, assigns, %{})

  defp sheet("correct", %{"entry" => id}, assigns) do
    case Enum.find(assigns.history, &(&1.id == id)) do
      nil -> nil
      entry -> with_person(:correct, entry.participant_id, assigns, %{entry: entry})
    end
  end

  defp sheet("tiebreaker", _params, assigns) do
    tied = assigns.standings |> Scoring.leaders() |> Enum.map(& &1.participant_id)
    %{kind: :game, name: "Tiebreaker", players: tied, error: nil}
  end

  defp sheet("game", _params, assigns),
    do: %{
      kind: :game,
      name: "",
      players: Enum.map(assigns.standings, & &1.participant_id),
      error: nil
    }

  defp sheet("players", _params, assigns) do
    case current_game(assigns) do
      nil -> nil
      game -> %{kind: :players, game: game, players: player_ids(game), error: nil}
    end
  end

  defp sheet("games", _params, _assigns), do: %{kind: :games, error: nil}
  defp sheet("finish", _params, _assigns), do: %{kind: :finish, error: nil}
  defp sheet(_other, _params, _assigns), do: nil

  defp with_person(kind, id, assigns, extra) do
    case Enum.find(assigns.standings, &(&1.participant_id == id)) do
      nil -> nil
      person -> Map.merge(%{kind: kind, person: person, error: nil}, extra)
    end
  end

  defp change_game(id, from, socket) do
    case Enum.find(socket.assigns.games, &(&1.id == id and &1.status == from)) do
      nil ->
        {:noreply, socket}

      %{status: :open} = game ->
        {:noreply, game |> Scoring.finish_game(opts(socket)) |> done(socket)}

      game ->
        {:noreply, game |> Scoring.resume_game(opts(socket)) |> done(socket)}
    end
  end

  # Failing to end the old game is no reason to lose the new one.
  defp end_previous(socket, %{"end_previous" => "true"}) do
    with %{status: :open} = game <- current_game(socket.assigns),
         do: Scoring.finish_game(game, opts(socket))
  end

  defp end_previous(_socket, _params), do: :ok

  defp current_game(%{games: games, game_id: id}), do: Enum.find(games, &(&1.id == id))
  defp player_ids(game), do: Enum.map(game.game_players, & &1.participant_id)

  # ---- Markup

  @impl true
  def render(assigns) do
    assigns =
      assign(assigns,
        game: current_game(assigns),
        open?: assigns.event.status == :open,
        people: Map.new(assigns.standings, &{&1.participant_id, &1}),
        game_names: Map.new(assigns.games, &{&1.id, &1.name})
      )

    ~H"""
    <Layouts.app flash={@flash} look={@event.theme}>
      <header class="flex items-end justify-between gap-4 pt-5 pb-4">
        <h1 class="display min-w-0 text-3xl">{@event.name}</h1>
        <.link
          href={~p"/events/#{@event.public_id}"}
          target="_blank"
          class="shrink-0 font-bold underline"
        >
          Big screen
        </.link>
      </header>

      <section :if={!@open?} id="finished" class="panel mb-5 text-center">
        <p class="display text-3xl">{result(@standings)}</p>
        <p class="mt-2 text-soft">Scores are locked. Reopen the night to change anything.</p>
        <.button id="reopen" phx-click="reopen" class="needs-live mt-4">Reopen the night</.button>
      </section>

      <section :if={@open?} class="tile sticky top-2 z-10 mb-4 flex flex-wrap items-center gap-2 p-3">
        <button
          :if={@game}
          id="current-game"
          phx-click="open"
          phx-value-sheet="games"
          class="min-w-0 flex-1 cursor-pointer px-2 py-1 text-left"
        >
          <span class="block text-sm text-soft">
            {if(@game.status == :open, do: "Now playing", else: "Finished game")}
          </span>
          <span class="display block truncate text-2xl">
            {@game.name} <.icon name="hero-chevron-down-mini" class="size-5" />
          </span>
        </button>
        <p :if={!@game} id="no-game" class="flex-1 px-2 font-semibold">
          Start a game to give out points.
        </p>
        <.button
          id="new-game"
          phx-click="open"
          phx-value-sheet="game"
          variant={if(@game, do: "plain", else: "primary")}
          class="needs-live"
        >
          New game
        </.button>
        <div :if={@game} class="flex w-full gap-2">
          <.button
            id="edit-players"
            phx-click="open"
            phx-value-sheet="players"
            class="needs-live flex-1"
          >
            Players
          </.button>
          <.button
            id="toggle-game"
            phx-click={if(@game.status == :open, do: "end-game", else: "resume-game")}
            phx-value-game={@game.id}
            class="needs-live flex-1"
          >
            {if(@game.status == :open, do: "End game", else: "Resume game")}
          </.button>
        </div>
      </section>

      <p :if={@standings == []} class="panel">
        No players yet. The host adds them on the setup page.
      </p>

      <ol id="people" class="space-y-3">
        <li
          :for={s <- @standings}
          id={"score-#{s.participant_id}"}
          class={["tile p-3", @game && s.participant_id not in player_ids(@game) && "opacity-70"]}
        >
          <div class="flex items-center gap-3">
            <.token emoji={s.emoji} color={s.color} />
            <div class="min-w-0 flex-1">
              <p class="display truncate text-xl">{s.name}</p>
              <p :if={@game && s.participant_id not in player_ids(@game)} class="text-sm text-soft">
                Sitting this one out
              </p>
            </div>
            <p class="score text-4xl" data-role="score">{s.score}</p>
          </div>
          <div :if={@open?} class="mt-3 flex gap-2">
            <.button
              :for={points <- Enum.sort(@event.quick_points)}
              phx-click="score"
              phx-value-participant={s.participant_id}
              phx-value-points={points}
              phx-value-request={@request_id}
              disabled={!@game}
              variant={if(points > 0, do: "primary", else: "plain")}
              class="needs-live score flex-1 px-1 text-2xl"
              aria-label={"#{signed(points)} for #{s.name}"}
            >
              {signed(points)}
            </.button>
            <.button
              phx-click="open"
              phx-value-sheet="custom"
              phx-value-participant={s.participant_id}
              disabled={!@game}
              class="needs-live px-4"
              aria-label={"Other amount for #{s.name}"}
            >
              <.icon name="hero-ellipsis-horizontal" class="size-6" />
            </.button>
          </div>
        </li>
      </ol>

      <section :if={@history != []} class="mt-8">
        <h2 class="display mb-3 text-2xl">History</h2>
        <ol id="history" class="tile divide-y divide-current/10 px-4">
          <li :for={e <- @history} id={"entry-#{e.id}"} class="flex items-center gap-3 py-3">
            <span class={["score w-12 text-2xl", e.undone? && "line-through opacity-50"]}>
              {signed(e.points)}
            </span>
            <span class={["min-w-0 flex-1", e.undone? && "opacity-60"]}>
              <span class="block truncate font-bold">{@people[e.participant_id].name}</span>
              <span class="block truncate text-sm text-soft">
                {@game_names[e.game_id]}{entry_note(e)}
              </span>
            </span>
            <span :if={@open? && !e.undone?} class="flex gap-1">
              <button
                phx-click="open"
                phx-value-sheet="correct"
                phx-value-entry={e.id}
                class="needs-live min-h-11 cursor-pointer px-2 font-bold underline"
              >
                Change
              </button>
              <button
                phx-click="undo"
                phx-value-entry={e.id}
                class="needs-live min-h-11 cursor-pointer px-2 font-bold underline"
              >
                Undo
              </button>
            </span>
          </li>
        </ol>
      </section>

      <.button
        :if={@open? && @standings != []}
        id="finish-night"
        phx-click="open"
        phx-value-sheet="finish"
        variant="danger"
        class="needs-live mt-8 w-full"
        style="color: var(--ink)"
      >
        Finish the night
      </.button>

      <div :if={@sheet} id="sheet-wrap" phx-window-keydown="close" phx-key="escape">
        <div class="sheet-back" phx-click="close"></div>
        <div id="sheet" class="sheet" role="dialog" aria-modal="true" aria-labelledby="sheet-title">
          <.sheet
            sheet={@sheet}
            standings={@standings}
            games={@games}
            game_id={@game_id}
            game={@game}
            request_id={@request_id}
          />
        </div>
      </div>
    </Layouts.app>
    """
  end

  defp sheet(%{sheet: %{kind: kind}} = assigns) when kind in [:custom, :correct] do
    ~H"""
    <h2 id="sheet-title" class="display text-2xl">
      {if(@sheet.kind == :custom,
        do: "Points for #{@sheet.person.name}",
        else: "Change #{signed(@sheet.entry.points)} for #{@sheet.person.name}"
      )}
    </h2>
    <.form for={%{}} id="amount-form" phx-submit={@sheet.kind} class="mt-4 space-y-4">
      <input
        :if={@sheet.kind == :custom}
        type="hidden"
        name="participant"
        value={@sheet.person.participant_id}
      />
      <input :if={@sheet.kind == :custom} type="hidden" name="request" value={@request_id} />
      <input :if={@sheet.kind == :correct} type="hidden" name="entry" value={@sheet.entry.id} />
      <fieldset class="flex gap-2">
        <legend class="sr-only">Give or take points</legend>
        <label class="chip flex-1 justify-center">
          <input type="radio" name="direction" value="give" checked={give?(@sheet)} /> Give
        </label>
        <label class="chip flex-1 justify-center">
          <input type="radio" name="direction" value="take" checked={!give?(@sheet)} /> Take away
        </label>
      </fieldset>
      <.input
        id="amount"
        name="amount"
        label="How many points?"
        value={@sheet[:entry] && abs(@sheet.entry.points)}
        inputmode="numeric"
        autocomplete="off"
        errors={List.wrap(@sheet.error)}
        phx-mounted={JS.focus()}
      />
      <.input
        :if={@sheet.kind == :custom}
        id="reason"
        name="reason"
        label="What for? (optional)"
        value=""
        maxlength="120"
        autocomplete="off"
      />
      <.actions label={if(@sheet.kind == :custom, do: "Save points", else: "Save change")} />
    </.form>
    """
  end

  defp sheet(%{sheet: %{kind: kind}} = assigns) when kind in [:game, :players] do
    ~H"""
    <h2 id="sheet-title" class="display text-2xl">
      {if(@sheet.kind == :game, do: "New game", else: "Who's playing #{@sheet.game.name}?")}
    </h2>
    <.form for={%{}} id="game-form" phx-submit="save-game" class="mt-4 space-y-4">
      <.input
        :if={@sheet.kind == :game}
        id="game-name"
        name="name"
        label="Which game?"
        value={@sheet.name}
        placeholder="Catan"
        maxlength="60"
        autocomplete="off"
        required
        phx-mounted={JS.focus()}
      />
      <%!-- Ignored after it opens, so scores arriving meanwhile don't undo the choices. --%>
      <div id="game-choices" phx-update="ignore" class="space-y-4">
        <fieldset>
          <legend class="mb-2 font-bold">Who's playing?</legend>
          <div class="flex flex-wrap gap-2">
            <label :for={s <- @standings} class="chip">
              <input
                type="checkbox"
                name="players[]"
                value={s.participant_id}
                checked={s.participant_id in @sheet.players}
              />
              <.token emoji={s.emoji} color={s.color} size="size-8 text-base" /> {s.name}
            </label>
          </div>
        </fieldset>
        <label
          :if={@sheet.kind == :game && @game && @game.status == :open}
          class="flex min-h-11 items-center gap-3 font-semibold"
        >
          <input
            type="checkbox"
            name="end_previous"
            value="true"
            checked
            class="size-5 accent-(--accent)"
          />
          {@game.name} is over
        </label>
      </div>
      <p :if={@sheet.error} id="sheet-error" role="alert" class="font-bold text-bad">
        {@sheet.error}
      </p>
      <.actions label={if(@sheet.kind == :game, do: "Start game", else: "Save players")} />
    </.form>
    """
  end

  defp sheet(%{sheet: %{kind: :games}} = assigns) do
    ~H"""
    <h2 id="sheet-title" class="display text-2xl">Score which game?</h2>
    <ul class="mt-4 space-y-2">
      <li :for={g <- @games}>
        <.button
          id={"pick-#{g.id}"}
          phx-click="pick-game"
          phx-value-game={g.id}
          variant={if(g.id == @game_id, do: "primary", else: "plain")}
          class="w-full justify-between"
        >
          <span class="truncate">{g.name}</span>
          <span class="font-semibold">{if(g.status == :open, do: "Playing", else: "Finished")}</span>
        </.button>
      </li>
    </ul>
    <.button phx-click="close" class="mt-4 w-full">Close</.button>
    """
  end

  defp sheet(%{sheet: %{kind: :finish}} = assigns) do
    assigns = assign(assigns, :leaders, Scoring.leaders(assigns.standings))

    ~H"""
    <%= if length(@leaders) > 1 do %>
      <h2 id="sheet-title" class="display text-2xl">It's a tie for first!</h2>
      <p class="mt-2">{names(Enum.map(@leaders, & &1.name))} are level on {hd(@leaders).score}.</p>
      <div class="mt-5 grid gap-3">
        <.button id="tiebreaker" phx-click="open" phx-value-sheet="tiebreaker" variant="primary">
          Play a tiebreaker
        </.button>
        <.button id="co-winners" phx-click="finish" phx-value-accept_tie="true" class="needs-live">
          Share the win and finish
        </.button>
        <.button phx-click="close">Keep playing</.button>
      </div>
    <% else %>
      <h2 id="sheet-title" class="display text-2xl">Finish the night?</h2>
      <p class="mt-2">
        {hd(@leaders).name} wins with {hd(@leaders).score}. Scores lock, and you can reopen the night if you need to.
      </p>
      <div class="mt-5 grid gap-3">
        <.button id="confirm-finish" phx-click="finish" variant="primary" class="needs-live">
          Finish the night
        </.button>
        <.button phx-click="close">Keep playing</.button>
      </div>
    <% end %>
    <p :if={@sheet.error} id="sheet-error" role="alert" class="mt-3 font-bold text-bad">
      {@sheet.error}
    </p>
    """
  end

  attr :label, :string, required: true

  defp actions(assigns) do
    ~H"""
    <div class="flex gap-3">
      <.button type="button" phx-click="close" class="flex-1">Cancel</.button>
      <.button variant="primary" class="needs-live flex-1">{@label}</.button>
    </div>
    """
  end

  defp entry_note(entry) do
    Enum.map_join([entry.reason, entry.undone? && "undone"], &if(&1, do: " · #{&1}", else: ""))
  end

  defp give?(%{entry: %{points: points}}), do: points > 0
  defp give?(_sheet), do: true

  defp result(standings) do
    case winners(standings) do
      [] -> "That's a wrap!"
      [winner] -> "#{winner.name} wins!"
      many -> "#{names(Enum.map(many, & &1.name))} share the win!"
    end
  end
end
