defmodule LeaderboardWeb.BoardLive do
  @moduledoc "The big screen: live standings for everyone in the room. View only."
  use LeaderboardWeb, :live_view

  import LeaderboardWeb.Live.Helpers

  alias Leaderboard.Scoring
  alias Leaderboard.Scoring.RankChanges

  @impl true
  def mount(%{"public_id" => public_id}, _session, socket) do
    case Scoring.get_event_by_public_id(public_id) do
      {:ok, event} ->
        if connected?(socket), do: subscribe(event)
        {:ok, socket |> assign(refreshing?: false) |> load(event)}

      {:error, _} ->
        {:ok,
         socket |> put_flash(:error, "There's no game night at that link.") |> redirect(to: ~p"/")}
    end
  end

  @impl true
  def handle_info(%Phoenix.Socket.Broadcast{}, socket), do: {:noreply, refresh_soon(socket)}

  def handle_info(:refresh, socket) do
    case Scoring.get_event_by_public_id(socket.assigns.event.public_id) do
      {:ok, event} ->
        refresh(socket, event)

      {:error, _} ->
        {:noreply,
         socket |> put_flash(:info, "This game night was deleted.") |> redirect(to: ~p"/")}
    end
  end

  defp refresh(socket, event) do
    %{standings: before, event: %{status: was}} = socket.assigns
    socket = socket |> assign(refreshing?: false) |> load(event)

    if was == :open and event.status == :finished do
      colors = Enum.map(winners(socket.assigns.standings), & &1.color)
      {:noreply, push_event(socket, "finale", %{colors: colors ++ ["#ffffff", "#ffd23f"]})}
    else
      {:noreply, celebrate(socket, before)}
    end
  end

  defp load(socket, event) do
    standings = Scoring.standings(event.id)
    playing = for game <- Scoring.list_games!(event.id), game.status == :open, do: game.name

    assign(socket,
      event: event,
      page_title: event.name,
      standings: standings,
      podium: if(winners(standings) == [], do: [], else: Enum.take(standings, 3)),
      playing: Enum.reverse(playing)
    )
  end

  defp celebrate(socket, before) do
    now = socket.assigns.standings
    changes = RankChanges.diff(before, now)
    people = Map.new(now, &{&1.participant_id, &1})

    if changes.points == [] do
      socket
    else
      leader = people[changes.new_leader]

      push_event(socket, "celebrate", %{
        points: for({id, change} <- changes.points, do: %{id: id, change: change}),
        leader: leader && %{name: leader.name, color: leader.color},
        comebacks: for({id, _places} <- changes.comebacks, do: people[id].name)
      })
    end
  end

  @impl true
  def render(assigns) do
    ~H"""
    <Layouts.stage flash={@flash} look={@event.theme}>
      <div id="board" class="board" phx-hook="Board">
        <header class="text-center">
          <h1 class="display text-[clamp(1.8rem,6.5vh,4.5rem)]">{@event.name}</h1>
          <p id="now-playing" class="mt-1 text-[clamp(1rem,2.8vh,1.8rem)] font-semibold text-soft">
            {status_line(@event, @standings, @playing)}
          </p>
        </header>

        <section :if={@podium != []} id="podium" class="podium" aria-label="Top three">
          <div
            :for={s <- @podium}
            id={"person-#{s.participant_id}"}
            class="step"
            data-person={s.participant_id}
            data-rank={s.rank}
          >
            <.token emoji={s.emoji} color={s.color} size={nil} />
            <div class="plinth" style={"--piece: #{s.color}"}>
              <span class="name display">{s.name}<.streak :if={s.streak?} /></span>
              <span class="score">{s.score}</span>
              <span class="text-[clamp(0.9rem,2.4vh,1.5rem)] font-bold text-soft">{ordinal(s.rank)}</span>
            </div>
          </div>
        </section>

        <section :if={@podium == []} class="grid place-content-center text-center">
          <p class="display text-[clamp(1.6rem,6vh,4rem)]">
            {if(@standings == [], do: "Waiting for players", else: "Who scores first?")}
          </p>
        </section>

        <section class="rest" id="rest" aria-label="Standings">
          <div
            :for={s <- Enum.drop(@standings, length(@podium))}
            id={"person-#{s.participant_id}"}
            class="tile row"
            data-person={s.participant_id}
            data-rank={s.rank}
          >
            <span :if={@podium != []} class="place score">{s.rank}</span>
            <.token emoji={s.emoji} color={s.color} size={nil} />
            <span class="name display">{s.name}<.streak :if={s.streak?} /></span>
            <span class="score">{s.score}</span>
          </div>
        </section>
      </div>
    </Layouts.stage>
    """
  end

  defp streak(assigns) do
    ~H"""
    <span class="ml-2" role="img" aria-label="On a streak" title="Gained points three games running">🔥</span>
    """
  end

  defp status_line(%{status: :finished}, standings, _playing) do
    case winners(standings) do
      [] -> "That's a wrap!"
      [winner] -> "#{winner.name} wins!"
      many -> "#{names(Enum.map(many, & &1.name))} share the win!"
    end
  end

  defp status_line(_event, _standings, []), do: "Between games"
  defp status_line(_event, _standings, playing), do: "Now playing: #{names(playing)}"

  defp ordinal(1), do: "1st"
  defp ordinal(2), do: "2nd"
  defp ordinal(3), do: "3rd"
end
