#!/usr/bin/env bash
# A private Postgres for development, kept in .dev/postgres. It listens on loopback only.
# Without Docker this is the default; `docker compose up -d db` works in its place.
set -euo pipefail
cd "$(dirname "$0")/.."
data=.dev/postgres
port=5432

listening() { (exec 3<>"/dev/tcp/127.0.0.1/$port") 2>/dev/null; }

case "${1:-start}" in
  start)
    if [ "${DATABASE:-postgres}" = sqlite ]; then mkdir -p .dev; exit 0; fi
    if listening; then exit 0; fi
    if [ ! -f "$data/PG_VERSION" ]; then
      mkdir -p "$data"
      initdb -D "$data" -U postgres --auth=trust --encoding=UTF8 --locale=C.UTF-8 >/dev/null
    fi
    pg_ctl -D "$data" -w -l .dev/postgres.log \
      -o "-p $port -c listen_addresses=127.0.0.1 -c unix_socket_directories=''" start >/dev/null
    echo "Postgres is running on 127.0.0.1:$port"
    ;;
  stop) pg_ctl -D "$data" -m fast stop ;;
  *) echo "usage: dev/db.sh start|stop" >&2; exit 2 ;;
esac
