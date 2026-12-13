#!/bin/zsh
# Stops what start.sh started: the app, the engine and PocketBase.
# Processes are stopped by the PIDs start.sh wrote, never by name.

set -u
ROOT="${0:A:h:h:h}"
LOGS="$ROOT/server/logs/mac"

osascript -e 'tell application id "com.ozcanorhandemirci.shiftplanner" to quit' >/dev/null 2>&1

for name in engine pocketbase; do
  f="$LOGS/$name.pid"
  [[ -f "$f" ]] || continue
  pid=$(<"$f")
  if kill -0 "$pid" 2>/dev/null; then
    kill "$pid"
    for _ in {1..10}; do kill -0 "$pid" 2>/dev/null || break; sleep 0.5; done
  fi
  rm -f "$f"
done
echo "Durduruldu."
