defmodule LeaderboardWeb.AdminSessionHTML do
  use LeaderboardWeb, :html

  def new(assigns) do
    ~H"""
    <Layouts.app flash={@flash}>
      <section class="panel mx-auto mt-10 max-w-md">
        <h1 class="display text-3xl">Set up a game night</h1>
        <p class="mt-2 text-soft">Enter the admin passphrase to create nights and add players.</p>
        <.form :let={f} for={%{}} id="login-form" action={~p"/admin/login"} class="mt-6 space-y-4">
          <.input
            field={f[:passphrase]}
            name="passphrase"
            type="password"
            label="Passphrase"
            value=""
            autocomplete="current-password"
            errors={List.wrap(@error)}
            required
          />
          <.button variant="primary" class="w-full">Sign in</.button>
        </.form>
      </section>
    </Layouts.app>
    """
  end
end
