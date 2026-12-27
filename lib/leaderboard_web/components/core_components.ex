defmodule LeaderboardWeb.CoreComponents do
  @moduledoc """
  The app's building blocks. Colors come from the theme variables in `assets/css/app.css`.
  """
  use Phoenix.Component

  alias Phoenix.LiveView.JS

  @doc "A short message shown over the page."
  attr :id, :string
  attr :flash, :map, default: %{}
  attr :title, :string, default: nil
  attr :kind, :atom, values: [:info, :error]
  attr :rest, :global
  slot :inner_block

  def flash(assigns) do
    assigns = assign_new(assigns, :id, fn -> "flash-#{assigns.kind}" end)

    ~H"""
    <div
      :if={msg = render_slot(@inner_block) || Phoenix.Flash.get(@flash, @kind)}
      id={@id}
      phx-click={JS.push("lv:clear-flash", value: %{key: @kind}) |> hide("##{@id}")}
      role={if(@kind == :error, do: "alert", else: "status")}
      class="notice"
      data-kind={@kind}
      {@rest}
    >
      <div>
        <p :if={@title} class="font-bold">{@title}</p>
        <p>{msg}</p>
      </div>
      <button type="button" class="cursor-pointer" aria-label="Close">
        <.icon name="hero-x-mark" class="size-5" />
      </button>
    </div>
    """
  end

  @doc "A button, or a link that looks like one."
  attr :rest, :global,
    include: ~w(href navigate patch method download target name value disabled type form)

  attr :class, :any, default: nil
  attr :variant, :string, values: ~w(primary plain danger), default: "plain"
  slot :inner_block, required: true

  def button(%{rest: rest} = assigns) do
    if rest[:href] || rest[:navigate] || rest[:patch] do
      ~H"""
      <.link class={["btn", @class]} data-variant={@variant} {@rest}>
        {render_slot(@inner_block)}
      </.link>
      """
    else
      ~H"""
      <button class={["btn", @class]} data-variant={@variant} {@rest}>
        {render_slot(@inner_block)}
      </button>
      """
    end
  end

  @doc "A labelled input that shows its own errors."
  attr :id, :any, default: nil
  attr :name, :any
  attr :label, :string, default: nil
  attr :hint, :string, default: nil
  attr :value, :any
  attr :type, :string, default: "text"
  attr :field, Phoenix.HTML.FormField
  attr :errors, :list, default: []
  attr :class, :any, default: nil

  attr :rest, :global,
    include: ~w(autocomplete disabled form inputmode max maxlength min minlength
                pattern placeholder readonly required step)

  def input(%{field: %Phoenix.HTML.FormField{} = field} = assigns) do
    assigns
    |> assign(field: nil, id: assigns.id || field.id)
    |> assign(:errors, assigns.errors ++ Enum.map(field.errors, &translate_error/1))
    |> assign_new(:name, fn -> field.name end)
    |> assign_new(:value, fn -> field.value end)
    |> input()
  end

  def input(assigns) do
    ~H"""
    <div class={@class}>
      <label :if={@label} for={@id} class="mb-1 block font-bold">{@label}</label>
      <input
        type={@type}
        id={@id}
        name={@name}
        value={Phoenix.HTML.Form.normalize_value(@type, @value)}
        class="field"
        aria-invalid={@errors != [] && "true"}
        aria-describedby={@errors != [] && "#{@id}-error"}
        {@rest}
      />
      <p :if={@hint && @errors == []} class="mt-1 text-sm text-soft">{@hint}</p>
      <p :if={@errors != []} id={"#{@id}-error"} class="mt-1 text-sm font-bold text-bad">
        {Enum.join(@errors, ". ")}
      </p>
    </div>
    """
  end

  @doc "A player's playing piece: their emoji on a disc of their color."
  attr :emoji, :string, required: true
  attr :color, :string, required: true
  attr :size, :any, default: "size-12 text-2xl"

  def token(assigns) do
    ~H"""
    <span class={["token", @size]} style={"--piece: #{@color}"} aria-hidden="true">{@emoji}</span>
    """
  end

  @doc """
  Renders a [Heroicon](https://heroicons.com).

  Heroicons come in three styles – outline, solid, and mini.
  By default, the outline style is used, but solid and mini may
  be applied by using the `-solid` and `-mini` suffix.

  You can customize the size and colors of the icons by setting
  width, height, and background color classes.

  Icons are extracted from the `deps/heroicons` directory and bundled within
  your compiled app.css by the plugin in `assets/vendor/heroicons.js`.

  ## Examples

      <.icon name="hero-x-mark" />
      <.icon name="hero-arrow-path" class="ml-1 size-3 motion-safe:animate-spin" />
  """
  attr :name, :string, required: true
  attr :class, :any, default: "size-4"

  def icon(%{name: "hero-" <> _} = assigns) do
    ~H"""
    <span class={[@name, @class]} />
    """
  end

  ## JS Commands

  def show(js \\ %JS{}, selector) do
    JS.show(js,
      to: selector,
      time: 300,
      transition:
        {"transition-all ease-out duration-300",
         "opacity-0 translate-y-4 sm:translate-y-0 sm:scale-95",
         "opacity-100 translate-y-0 sm:scale-100"}
    )
  end

  def hide(js \\ %JS{}, selector) do
    JS.hide(js,
      to: selector,
      time: 200,
      transition:
        {"transition-all ease-in duration-200", "opacity-100 translate-y-0 sm:scale-100",
         "opacity-0 translate-y-4 sm:translate-y-0 sm:scale-95"}
    )
  end

  @doc """
  Translates an error message using gettext.
  """
  def translate_error({msg, opts}) do
    # You can make use of gettext to translate error messages by
    # uncommenting and adjusting the following code:

    # if count = opts[:count] do
    #   Gettext.dngettext(LeaderboardWeb.Gettext, "errors", msg, msg, count, opts)
    # else
    #   Gettext.dgettext(LeaderboardWeb.Gettext, "errors", msg, opts)
    # end

    Enum.reduce(opts, msg, fn {key, value}, acc ->
      String.replace(acc, "%{#{key}}", fn _ -> to_string(value) end)
    end)
  end

  @doc """
  Translates the errors for a field from a keyword list of errors.
  """
  def translate_errors(errors, field) when is_list(errors) do
    for {^field, {msg, opts}} <- errors, do: translate_error({msg, opts})
  end
end
