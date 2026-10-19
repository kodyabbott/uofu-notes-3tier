#!/usr/bin/env bash
# Generates CPU load on the app servers through the public web server.
#
# Usage: ./run.sh <url> [workers] [seconds]
# Example: ./run.sh "http://<web-server-ip>/load.php?ms=500" 8 600
set -euo pipefail

URL=${1:?usage: run.sh <url> [workers] [seconds]}
WORKERS=${2:-8}
DURATION=${3:-600}
END=$((SECONDS + DURATION))

echo "Sending requests to $URL with $WORKERS workers for ${DURATION}s"

for _ in $(seq "$WORKERS"); do
  (
    while [ "$SECONDS" -lt "$END" ]; do
      curl -s -o /dev/null --max-time 10 "$URL" || true
    done
  ) &
done

wait
echo "Done"
