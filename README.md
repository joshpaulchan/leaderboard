# Leaderboard

A live leaderboard for game nights. One person keeps score on a phone, and everyone watches the
standings on the TV.

- Create a night, add players, and get two links: one for the TV, one for the scorekeeper.
- Give or take any number of points. Every change belongs to a game, such as "Catan".
- Undo or change anything from the history. Nothing is ever erased.
- The TV shows a podium, points as they land, streaks, comebacks and lead changes.
- Finish the night to lock the scores. A tie for first can go to a tiebreaker or be shared.

Built with Elixir, [Ash](https://ash-hq.org), Phoenix LiveView and SQLite.

## Run it

Install [mise](https://mise.jdx.dev), then:

```sh
mise trust && mise install
mise run setup
mise run dev
```

Open <http://localhost:4000/admin> and sign in with `game night`. There is a demo night to look at.
Other devices on your network can use your computer's address in place of `localhost`; open the admin
page at that address so the links it shows work on them too.

The data is one SQLite file, `.dev/leaderboard.db`, so there is no database server to run.

On a Linux version without a prebuilt Erlang, `mise install` compiles it. That needs a C compiler and
the OpenSSL headers.

| Command | What it does |
|---|---|
| `mise run dev` | Runs the app and reloads as you edit |
| `mise run test` | Runs the tests |
| `mise run ci` | Runs the lint checks and tests that CI runs |
| `mise run db-reset` | Deletes the development data and starts again with the demo |
| `mise run stack` | Runs the container image on port 8080 (needs Docker) |

## Deploy it

Each release publishes `ghcr.io/joshpaulchan/leaderboard:<version>`. It needs a volume at
`/data` for its database, and these settings:

| Variable | Meaning |
|---|---|
| `SECRET_KEY_BASE` | At least 64 random characters, such as from `mix phx.gen.secret` |
| `PHX_HOST` | The host people open, such as `scores.example.com` |
| `ADMIN_PASSPHRASE` | At least 12 characters. Changing it signs every admin out |
| `PORT` | Defaults to `8080` |
| `DATABASE_PATH` | Defaults to `/data/leaderboard.db` |

- Put it behind a proxy that handles HTTPS, passes WebSockets through and sets `X-Forwarded-Proto`.
- Run one copy, and stop the old one before starting a new one. The database is a file, and live
  updates and the sign-in limit aren't shared between copies.
- Use a local or block volume that user 65532 can write to. SQLite is unsafe on most network file shares.
- To back it up while it runs, use `sqlite3 leaderboard.db ".backup copy.db"`; don't just copy the file.
- It runs as user 65532 and writes only to `/data` and `/tmp`, so the rest of the filesystem can be read-only.
- `/healthz` says the app is running. `/readyz` says it can also reach the database.

## How it fits together

`lib/leaderboard/scoring.ex` lists everything the app can do. The screens in
`lib/leaderboard_web/live/` call only those functions, and the rules live beneath them in
`lib/leaderboard/scoring/`. Totals are always added up from the point entries, so a total can't
disagree with the history. Undoing adds an opposite entry.

## Releases

Every pull request merged to `main` is released once the checks pass. Label it `major`, `minor` or
`patch` to choose the version, or `no-release` to skip it. Without a label it is a minor release.

## License

[Apache 2.0](LICENSE). The fonts in `priv/static/fonts` are under the SIL Open Font License, and
canvas-confetti is under the ISC license.
