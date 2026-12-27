defmodule LeaderboardWeb.Live.AdminForms do
  @moduledoc "Forms used on the host's pages."
  use Phoenix.Component

  import LeaderboardWeb.CoreComponents
  import LeaderboardWeb.Live.Helpers

  alias Leaderboard.Scoring.Event

  @emoji ~w(🦊 🐙 🐸 🦉 🐢 🐝 🦄 🐧 🦖 🐳 🦁 🐼 🐨 🦩 🦔 🐲 👾 🤖 👻 🧙 🍕 🌮 🍩 🎲)
  @colors ~w(#f97316 #ec4899 #22c55e #3b82f6 #eab308 #a855f7 #14b8a6 #ef4444 #64748b #84cc16)

  attr :id, :string, required: true
  attr :params, :map, required: true
  attr :error, :string, default: nil
  attr :submit, :string, required: true
  attr :label, :string, required: true

  def event_form(assigns) do
    assigns = assign(assigns, :themes, Event.themes())

    ~H"""
    <.form for={%{}} id={@id} phx-submit={@submit} class="mt-4 space-y-4">
      <.input
        id={"#{@id}-name"}
        name="name"
        label="Name"
        value={@params["name"]}
        placeholder="Friday game night"
        maxlength="60"
        required
      />
      <.input
        id={"#{@id}-date"}
        name="date"
        type="date"
        label="Date"
        value={@params["date"]}
        required
      />
      <.input
        id={"#{@id}-points"}
        name="quick_points"
        label="Quick point buttons"
        hint="Up to six amounts, separated by commas."
        value={@params["quick_points"] || "-1, 1"}
        autocomplete="off"
        required
      />
      <fieldset>
        <legend class="mb-2 font-bold">Look</legend>
        <div class="flex flex-wrap gap-2">
          <label :for={theme <- @themes} class="chip pl-3">
            <input
              type="radio"
              name="theme"
              value={theme}
              checked={(@params["theme"] || "neon") == to_string(theme)}
            />
            {String.capitalize(to_string(theme))}
          </label>
        </div>
      </fieldset>
      <p :if={@error} role="alert" class="font-bold text-bad">{@error}</p>
      <.button variant="primary" class="w-full">{@label}</.button>
    </.form>
    """
  end

  attr :player, :any, default: nil
  attr :count, :integer, required: true, doc: "used to suggest a different piece each time"
  attr :error, :string, default: nil

  def player_form(assigns) do
    assigns =
      assign(assigns,
        emoji: @emoji,
        colors: @colors,
        chosen_emoji: chosen(assigns.player, :emoji, @emoji, assigns.count),
        chosen_color: chosen(assigns.player, :color, @colors, assigns.count),
        # A fresh id after each save gives an empty form.
        key: if(assigns.player, do: assigns.player.id, else: "new-#{assigns.count}")
      )

    ~H"""
    <.form for={%{}} id="player-form" phx-submit="save-player" class="mt-4">
      <div id={"player-fields-#{@key}"} class="space-y-4">
        <.input
          id={"player-name-#{@key}"}
          name="name"
          label="Name"
          value={@player && @player.name}
          maxlength="24"
          autocomplete="off"
          required
        />
        <fieldset>
          <legend class="mb-2 font-bold">Piece</legend>
          <div class="flex flex-wrap gap-1.5">
            <label :for={e <- @emoji} class="chip p-1.5 text-2xl">
              <input type="radio" name="emoji" value={e} checked={e == @chosen_emoji} aria-label={e} /> {e}
            </label>
          </div>
        </fieldset>
        <fieldset>
          <legend class="mb-2 font-bold">Color</legend>
          <div class="flex flex-wrap gap-1.5">
            <label :for={c <- @colors} class="chip p-1.5">
              <input
                type="radio"
                name="color"
                value={c}
                checked={c == @chosen_color}
                aria-label={"Color #{c}"}
              />
              <span class="token size-8" style={"--piece: #{c}"}></span>
            </label>
          </div>
        </fieldset>
        <p :if={@error} role="alert" class="font-bold text-bad">{@error}</p>
        <div class="flex gap-3">
          <.button :if={@player} type="button" phx-click="cancel-player" class="flex-1">Cancel</.button>
          <.button variant="primary" class="flex-1">{if(@player,
            do: "Save player",
            else: "Add player"
          )}</.button>
        </div>
      </div>
    </.form>
    """
  end

  defp chosen(nil, _field, options, count), do: Enum.at(options, rem(count, length(options)))
  defp chosen(player, field, _options, _count), do: Map.fetch!(player, field)

  @doc "Reads the event form. Point buttons are typed as `-1, 1, 5`."
  def event_attrs(params) do
    parsed =
      params
      |> Map.get("quick_points", "")
      |> String.replace("−", "-")
      |> String.split(",", trim: true)
      |> Enum.map(&Integer.parse(String.trim(&1)))

    if Enum.all?(parsed, &match?({_, ""}, &1)) do
      {:ok,
       params
       |> Map.take(~w(name date theme))
       |> Map.put("quick_points", Enum.map(parsed, &elem(&1, 0)))}
    else
      {:error, "Quick point buttons must be whole numbers separated by commas"}
    end
  end

  def event_params(event) do
    %{
      "name" => event.name,
      "date" => Date.to_iso8601(event.date),
      "theme" => to_string(event.theme),
      "quick_points" => Enum.join(event.quick_points, ", ")
    }
  end

  def message({:error, message}) when is_binary(message), do: message
  def message({:error, error}), do: error_message(error)
end
