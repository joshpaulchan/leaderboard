# Leaderboard

A live leaderboard for game nights. One person keeps score on a phone, and everyone watches the
standings on the TV.

- Create a night, add players, and get two links: one for the TV, one for the scorekeeper.
- Give or take any number of points. Every change belongs to a game, such as "Catan".
- Undo or change anything from the history. Nothing is ever erased.
- The TV shows a podium, points as they land, streaks, comebacks and lead changes.
- Finish the night to lock the scores. A tie for first can go to a tiebreaker or be shared.

Built with Elixir, [Ash](https://ash-hq.org), Phoenix LiveView, and Postgres or SQLite.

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

`mise run setup` starts its own Postgres, so Docker isn't needed. If something already listens on
port 5432, that is used instead, with the user and password `postgres`. To use Docker for it, run
`docker compose up -d db` first.

To use SQLite instead, put `DATABASE=sqlite` in front of any of these commands, as in
`DATABASE=sqlite mise run dev`. The data is then one file, `.dev/leaderboard.db`.

On a Linux version without a prebuilt Erlang, `mise install` compiles it. That needs a C compiler and
the OpenSSL headers.

| Command | What it does |
|---|---|
| `mise run dev` | Runs the app and reloads as you edit |
| `mise run test` | Runs the tests |
| `mise run ci` | Runs the lint checks and tests that CI runs |
| `mise run db-reset` | Deletes the development data and starts again with the demo |
| `mise run stack` | Runs the container image and its database on port 8080 (needs Docker) |

## Deploy it

Each release publishes `ghcr.io/joshpaulchan/leaderboard:<version>`. The same image runs on Postgres or
SQLite, whichever `DATABASE_URL` names:

| `DATABASE_URL` | Database |
|---|---|
| `postgres://user:password@host/database` | Postgres 18. `postgresql://` and `ecto://` work too |
| `sqlite:///data/leaderboard.db` | SQLite, in that file. Mount a volume at `/data`, and note the three slashes |

SQLite is the simpler one: a single file and no server. Choose Postgres if you already run it, or if the
app can't have a disk of its own. Nothing moves the data from one to the other.

It also needs these settings:

| Variable | Meaning |
|---|---|
| `SECRET_KEY_BASE` | At least 64 random characters, such as from `mix phx.gen.secret` |
| `PHX_HOST` | The host people open, such as `scores.example.com` |
| `ADMIN_PASSPHRASE` | At least 12 characters. Changing it signs every admin out |
| `PORT` | Defaults to `8080` |
| `POOL_SIZE` | Postgres connections to keep open. Defaults to `10` |

- Put it behind a proxy that handles HTTPS, passes WebSockets through and sets `X-Forwarded-Proto`.
- Run one copy. Live updates and the sign-in limit aren't shared between copies.
- It runs as user 65532 and writes only to `/tmp`, and to `/data` with SQLite, so the rest of the
  filesystem can be read-only.
- With Postgres, the database user must be able to create tables: the app updates them when it starts.
- With SQLite, stop the old copy before starting a new one. Use a local or block volume that user 65532
  can write to, since SQLite is unsafe on most network file shares. To back it up while it runs, use
  `sqlite3 leaderboard.db ".backup copy.db"`; don't just copy the file.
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
