# A half-played demo night, so there is something to look at. Run with `mise run db-reset`
# or `mix run priv/repo/seeds.exs`. Does nothing once any night exists.
alias Leaderboard.Scoring
alias Leaderboard.Scoring.Actor

admin = [actor: Actor.admin()]

if Scoring.list_events!(admin) == [] do
  event = Scoring.create_event!(%{name: "Demo Game Night"}, admin)
  keeper = [actor: Actor.scorekeeper(event)]

  people =
    for {name, emoji, color} <- [
          {"Ana", "🦊", "#f97316"},
          {"Ben", "🐙", "#ec4899"},
          {"Cy", "🐸", "#22c55e"},
          {"Dee", "🦉", "#3b82f6"},
          {"Eli", "🐢", "#eab308"}
        ],
        into: %{} do
      player = Scoring.create_player!(%{name: name, emoji: emoji, color: color}, admin)
      {name, Scoring.add_participant!(event.id, player.id, admin)}
    end

  for {name, results} <- [
        {"Catan", [{"Ana", 1}, {"Ben", 1}, {"Cy", -1}]},
        {"Azul", [{"Ana", 1}, {"Dee", 1}]},
        {"Codenames", [{"Ana", 1}, {"Ben", 1}, {"Eli", 1}]}
      ] do
    game = Scoring.create_game!(event.id, name, %{}, keeper)

    for {who, points} <- results,
        do: Scoring.record_points!(game.id, people[who].id, points, %{}, keeper)

    if name != "Codenames", do: Scoring.finish_game!(game, keeper)
  end

  IO.puts("Created the demo night. Sign in at /admin to find its links.")
end
