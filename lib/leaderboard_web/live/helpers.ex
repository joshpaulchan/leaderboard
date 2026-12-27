defmodule LeaderboardWeb.Live.Helpers do
  @moduledoc "Small things the live screens share."

  alias Leaderboard.Scoring

  @doc "Turns an error from the scoring functions into a sentence for the person using the app."
  def error_message(error) do
    error
    |> Ash.Error.to_error_class()
    |> Map.get(:errors, [])
    |> Enum.map_join(". ", &describe/1)
    |> case do
      "" -> "That didn't work. Please try again."
      message -> String.capitalize(String.first(message)) <> String.slice(message, 1..-1//1)
    end
  end

  defp describe(%Ash.Error.Changes.Required{field: field}), do: "#{label(field)} is required"

  defp describe(%{message: message} = error) when is_binary(message) do
    text =
      Enum.reduce(Map.get(error, :vars) || [], message, fn {key, value}, text ->
        String.replace(text, "%{#{key}}", fn _ -> to_string(value) end)
      end)

    case Map.get(error, :field) do
      field when field in [nil, :accept_tie] -> text
      field -> "#{label(field)} #{text}"
    end
  end

  defp describe(%Ash.Error.Forbidden.Policy{}), do: "this link can't change that"
  defp describe(_error), do: "that didn't work. Please try again"

  defp label(:participant_id), do: "that player"
  defp label(field), do: field |> to_string() |> String.replace("_", " ")

  @doc "Listens for every change to the event."
  def subscribe(event), do: LeaderboardWeb.Endpoint.subscribe("event:#{event.id}")

  @doc """
  Several changes can arrive for one action, such as a correction. This gathers them so the
  screen refreshes once: it sends `:refresh` shortly after the first.
  """
  def refresh_soon(%{assigns: %{refreshing?: true}} = socket), do: socket

  def refresh_soon(socket) do
    Process.send_after(self(), :refresh, 60)
    Phoenix.Component.assign(socket, :refreshing?, true)
  end

  @doc "`5`, `-3`"
  def signed(points) when points > 0, do: "+#{points}"
  def signed(points), do: "−#{abs(points)}"

  @doc "Names joined for reading: `Ana, Ben and Cy`."
  def names([]), do: ""
  def names([one]), do: one
  def names(many), do: Enum.join(Enum.drop(many, -1), ", ") <> " and " <> List.last(many)

  @doc "Who won, or shares the win. Nil while nobody has any points."
  def winners(standings) do
    if Enum.any?(standings, &(&1.score != 0)), do: Scoring.leaders(standings), else: []
  end
end
