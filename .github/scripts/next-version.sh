#!/usr/bin/env bash
# Prints the next version tag, or nothing if there is nothing to release.
# Usage: next-version.sh [latest tag] < pull-requests.json
# Input: [{"labels": ["patch"], "bot": false}, ...], the pull requests merged since that tag.
set -euo pipefail
latest=${1:-}

level=$(jq -r '
  map(select(.labels | index("no-release") | not)
    | if (.labels | index("major")) then 3
      elif (.labels | index("minor")) then 2
      elif (.labels | index("patch")) or .bot then 1
      else 2 end)
  | max // 0')

[ "$level" != 0 ] || exit 0
if [ -z "$latest" ]; then
  echo v0.1.0
  exit 0
fi
if ! [[ $latest =~ ^v([0-9]+)\.([0-9]+)\.([0-9]+)$ ]]; then
  echo "not a version tag: $latest" >&2
  exit 1
fi
case $level in
  3) echo "v$((BASH_REMATCH[1] + 1)).0.0" ;;
  2) echo "v${BASH_REMATCH[1]}.$((BASH_REMATCH[2] + 1)).0" ;;
  1) echo "v${BASH_REMATCH[1]}.${BASH_REMATCH[2]}.$((BASH_REMATCH[3] + 1))" ;;
esac
