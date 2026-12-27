defmodule LeaderboardWeb.Layouts do
  @moduledoc "The page shells: `app` for setup and scoring, `stage` for the big screen."
  use LeaderboardWeb, :html

  embed_templates "layouts/*"

  attr :flash, :map, required: true
  attr :look, :atom, default: :neon
  attr :wide, :boolean, default: false
  attr :signed_in, :boolean, default: false
  slot :inner_block, required: true

  def app(assigns) do
    ~H"""
    <div class="stage" data-look={@look}>
      <div class={["mx-auto px-4 pb-24 sm:px-6", if(@wide, do: "max-w-5xl", else: "max-w-3xl")]}>
        <header :if={@signed_in} class="flex items-center justify-between py-4">
          <.link navigate={~p"/admin"} class="display text-xl">Leaderboard</.link>
          <.link href={~p"/admin/login"} method="delete" class="font-bold underline">Sign out</.link>
        </header>
        <main>{render_slot(@inner_block)}</main>
      </div>
      <.flash_group flash={@flash} />
    </div>
    """
  end

  attr :flash, :map, required: true
  attr :look, :atom, required: true
  slot :inner_block, required: true

  def stage(assigns) do
    ~H"""
    <div class="stage" data-look={@look}>
      <main>{render_slot(@inner_block)}</main>
      <.flash_group flash={@flash} />
    </div>
    """
  end

  attr :flash, :map, required: true
  attr :id, :string, default: "flash-group"

  def flash_group(assigns) do
    ~H"""
    <div id={@id} class="notices" aria-live="polite">
      <.flash kind={:info} flash={@flash} />
      <.flash kind={:error} flash={@flash} />
      <.flash
        id="client-error"
        kind={:error}
        title="Connection lost"
        phx-disconnected={
          show(".phx-client-error #client-error")
          |> JS.remove_attribute("hidden", to: ".phx-client-error #client-error")
        }
        phx-connected={hide("#client-error") |> JS.set_attribute({"hidden", ""})}
        hidden
      >
        Reconnecting. Scores can't be changed until it's back.
      </.flash>
      <.flash
        id="server-error"
        kind={:error}
        title="Something went wrong"
        phx-disconnected={
          show(".phx-server-error #server-error")
          |> JS.remove_attribute("hidden", to: ".phx-server-error #server-error")
        }
        phx-connected={hide("#server-error") |> JS.set_attribute({"hidden", ""})}
        hidden
      >
        Reloading this page.
      </.flash>
    </div>
    """
  end
end
