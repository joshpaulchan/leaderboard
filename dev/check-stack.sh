#!/usr/bin/env bash
# Starts the image with Docker Compose under its own project name, checks it, and removes it.
set -euo pipefail
cd "$(dirname "$0")/.."
compose() { docker compose --project-name leaderboard-check "$@"; }
finish() {
  local status=$?
  [ "$status" = 0 ] || compose logs --tail 60
  compose down --volumes
  exit "$status"
}
trap finish EXIT

compose up --detach --build
dev/check-app.sh http://localhost:8080

[ "$(compose exec -T app id -u)" = 65532 ] || { echo "FAIL runs as the wrong user"; exit 1; }
echo "ok   runs as an ordinary user"
if compose exec -T app touch /app/x 2>/dev/null; then
  echo "FAIL the filesystem is writable"
  exit 1
fi
echo "ok   filesystem is read-only"

compose exec -T app test -s /data/leaderboard.db || { echo "FAIL the database is not in /data"; exit 1; }
compose restart app
dev/check-app.sh http://localhost:8080 >/dev/null
echo "ok   restarts on the same data"
