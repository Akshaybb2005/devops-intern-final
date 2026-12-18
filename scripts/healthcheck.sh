#!/bin/bash
# healthcheck.sh [URL] - assert that URL returns HTTP 200.
#   URL      defaults to http://localhost:8080
#   RETRIES  env var, attempts before giving up (default 1)
#   DELAY    env var, seconds between attempts (default 2)
# Exit codes: 0 = HTTP 200, 1 = unhealthy, 2 = usage/dependency error.
set -euo pipefail

URL="${1:-http://localhost:8080}"
RETRIES="${RETRIES:-1}"
DELAY="${DELAY:-2}"

if ! command -v curl >/dev/null 2>&1; then
  echo "ERROR: curl is required but not installed" >&2
  exit 2
fi

case "$RETRIES" in
  ''|*[!0-9]*)
    echo "ERROR: RETRIES must be a positive integer" >&2
    exit 2
    ;;
esac

if [ "$RETRIES" -lt 1 ]; then
  echo "ERROR: RETRIES must be >= 1" >&2
  exit 2
fi

case "$DELAY" in
  ''|*[!0-9]*)
    echo "ERROR: DELAY must be a non-negative integer" >&2
    exit 2
    ;;
esac

attempt=1
while :; do
  code=$(curl -s -o /dev/null -w '%{http_code}' --max-time 5 "$URL" || true)
  if [ "$code" = "200" ]; then
    echo "OK: $URL returned HTTP 200 (attempt $attempt)"
    exit 0
  fi
  if [ "$attempt" -ge "$RETRIES" ]; then
    echo "FAIL: $URL returned HTTP ${code:-000} after $attempt attempt(s) (expected 200)" >&2
    exit 1
  fi
  attempt=$((attempt + 1))
  sleep "$DELAY"
done