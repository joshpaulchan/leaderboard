#!/usr/bin/env bash
# Starts the image on each database with Docker Compose, checks it, and removes it.
set -euo pipefail
cd "$(dirname "$0")/.."
compose() { docker compose --project-name leaderboard-check --profile postgres --profile sqlite "$@"; }
finish() {
  local status=$?
  [ "$status" = 0 ] || compose logs --tail 60
  compose down --volumes
  exit "$status"
}
trap finish EXIT

compose build app
if docker run --rm leaderboard:dev >/dev/null 2>&1; then
  echo "FAIL starts without being told which database to use"
  exit 1
fi
echo "ok   refuses to start without a database"
if docker run --rm --env DATABASE_URL=mysql://db/app leaderboard:dev >/dev/null 2>&1; then
  echo "FAIL starts with a database it doesn't support"
  exit 1
fi
echo "ok   refuses a database it doesn't support"

for app in app app-sqlite; do
  echo "--- $app"
  compose up --detach --no-build "$app"
  dev/check-app.sh http://localhost:8080

  [ "$(compose exec -T "$app" id -u)" = 65532 ] || { echo "FAIL runs as the wrong user"; exit 1; }
  echo "ok   runs as an ordinary user"
  if compose exec -T "$app" touch /app/x 2>/dev/null; then
    echo "FAIL the filesystem is writable"
    exit 1
  fi
  echo "ok   filesystem is read-only"

  compose restart "$app"
  dev/check-app.sh http://localhost:8080 >/dev/null
  echo "ok   restarts on the same data"
  compose stop "$app"
done
