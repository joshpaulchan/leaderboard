#!/usr/bin/env bash
# Checks a running production build. Usage: dev/check-app.sh http://localhost:8080
set -euo pipefail
url=${1:?usage: dev/check-app.sh URL}

for _ in $(seq 1 60); do
  curl -sf -o /dev/null "$url/readyz" && break
  sleep 1
done

# expect <status> <what> <curl arguments...>
expect() {
  local want=$1 what=$2 got
  shift 2
  got=$(curl -s -o /dev/null -w '%{http_code}' --max-time 5 "$@" || true)
  if [ "$got" != "$want" ]; then
    echo "FAIL $what: expected $want, got $got"
    exit 1
  fi
  echo "ok   $what"
}

socket=(--http1.1 -H "Connection: Upgrade" -H "Upgrade: websocket"
  -H "Sec-WebSocket-Version: 13" -H "Sec-WebSocket-Key: dGVzdGluZ3Rlc3Rpbmcxcg=="
  --max-time 2 "$url/live/websocket?vsn=2.0.0")

expect 200 "process is up" "$url/healthz"
expect 200 "database is reachable" "$url/readyz"
expect 200 "home page" "$url/"
expect 302 "admin needs signing in" "$url/admin"
expect 302 "tables exist, unknown night goes home" "$url/events/unknown"
expect 101 "live updates connect" -H "Origin: $url" "${socket[@]}"
expect 403 "live updates refuse other sites" -H "Origin: https://example.com" "${socket[@]}"

for path in $(curl -s "$url/" | grep -oE '/(assets|fonts)/[^"]+'); do
  expect 200 "$path" "$url$path"
done
