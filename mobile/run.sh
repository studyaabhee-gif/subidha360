#!/usr/bin/env bash
# Runs the app in your browser at http://localhost:5050 on macOS or Linux.
# The Windows equivalent is run.ps1. Start the backend first: ../backend/run.sh
# Set FLUTTER to use a specific Flutter, e.g. FLUTTER=~/flutter-3.47.9/bin/flutter ./run.sh
set -euo pipefail
cd "$(dirname "$0")"

port=5050
url="http://localhost:$port"
flutter="${FLUTTER:-flutter}"

# Open the page once the server answers. The first build can take a minute.
(
    for _ in $(seq 180); do
        sleep 2
        if curl -fs -o /dev/null --max-time 2 "$url"; then
            if command -v open >/dev/null; then open "$url"; else xdg-open "$url"; fi
            exit
        fi
    done
) &
opener=$!
trap 'kill "$opener" 2>/dev/null || true' EXIT

echo "Starting the app. Your browser opens at $url when it's ready (first time: up to a minute)."
echo "Press r here to reload after code changes. The page reloads by itself; don't refresh it too."
echo "Keep the app open in ONE tab only. Extra tabs or manual refreshes make the debugger print"
echo "'Cannot find context with specified id' errors. They are harmless; the reload still worked."
echo "Press q to stop."
"$flutter" run -d web-server --web-port=$port --web-hostname=localhost "$@"
