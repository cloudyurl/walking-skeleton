#!/usr/bin/env bash
# Succeeds once $BASE_URL has answered with $EXPECTED_COMMIT five times in a row.
set -euo pipefail
: "${BASE_URL:?}" "${EXPECTED_COMMIT:?}"
streak=0
for _ in $(seq 1 120); do
  commit="$(curl -fsS -m 5 "$BASE_URL/api/version" 2>/dev/null | jq -r .commit || true)"
  if [ "$commit" = "$EXPECTED_COMMIT" ]; then streak=$((streak + 1)); else streak=0; fi
  [ "$streak" -ge 5 ] && { echo "$BASE_URL is running $commit"; exit 0; }
  sleep 5
done
echo "Timed out: $BASE_URL last answered with '${commit:-nothing}'" >&2
exit 1
