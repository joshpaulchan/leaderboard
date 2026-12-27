defmodule LeaderboardWeb.HomeHTML do
  use LeaderboardWeb, :html

  def show(assigns) do
    ~H"""
    <Layouts.app flash={@flash}>
      <section class="mx-auto mt-12 max-w-2xl text-center">
        <div class="flex justify-center gap-3" aria-hidden="true">
          <.token
            :for={{emoji, color} <- [{"🦊", "#f97316"}, {"🐙", "#ec4899"}, {"🐸", "#22c55e"}]}
            emoji={emoji}
            color={color}
            size="size-16 text-4xl"
          />
        </div>
        <h1 class="display mt-8 text-5xl sm:text-6xl">Who's winning?</h1>
        <p class="mx-auto mt-4 max-w-md text-lg text-soft">
          Keep score from your phone and put the standings on the TV.
        </p>
        <.button variant="primary" href={~p"/admin"} class="mt-8 text-xl">Set up a game night</.button>
        <p class="mt-6 text-sm text-soft">Joining a night? Open the link the host gave you.</p>
      </section>
    </Layouts.app>
    """
  end
end
