#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
failed=0
check() { # <latest> <pull requests> <expected>
  local got
  got=$(./next-version.sh "$1" <<<"$2" 2>/dev/null) || got=error
  [ "$got" = "$3" ] || { echo "FAIL next-version '$1' $2: expected '$3', got '$got'"; failed=1; }
}
check "" '[{"labels":[],"bot":false}]' v0.1.0
check "" '[]' ""
check v0.1.0 '[]' ""
check v0.1.9 '[{"labels":[],"bot":false}]' v0.2.0
check v0.1.9 '[{"labels":["patch"],"bot":false}]' v0.1.10
check v0.1.9 '[{"labels":["dependencies"],"bot":true}]' v0.1.10
check v0.9.3 '[{"labels":["major"],"bot":false}]' v1.0.0
check v1.2.3 '[{"labels":["patch"],"bot":false},{"labels":["minor"],"bot":false}]' v1.3.0
check v1.2.3 '[{"labels":["no-release"],"bot":false}]' ""
check v1.2.3 '[{"labels":["no-release"],"bot":false},{"labels":["patch"],"bot":false}]' v1.2.4
check nonsense '[{"labels":[],"bot":false}]' error
[ "$failed" = 0 ] && echo "next-version: ok"
exit "$failed"
