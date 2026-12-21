#!/usr/bin/env bash
# Starts the API on macOS or Linux. The Windows equivalent is run.ps1.
# Settings come from backend/.env, which git ignores. The first run creates it
# with development settings and a random JWT secret; see .env.example for the rest.
set -euo pipefail
cd "$(dirname "$0")"

if [ ! -f .env ]; then
    umask 077
    printf 'APP_ENV=development\nJWT_SECRET=%s\n' "$(openssl rand -hex 32)" > .env
    echo "Created backend/.env with development settings."
fi

set -a
. ./.env
set +a

# Without a hosted database or Redis, use the ones from docker-compose.yml.
listening() { nc -z localhost "$1" >/dev/null 2>&1; }
need_mongo=; need_redis=
[ -n "${MONGO_URI:-}" ] || need_mongo=1
[ -n "${REDIS_URL:-}" ] || [ -n "${REDIS_ADDR:-}" ] || listening 6379 || need_redis=1

if [ -n "$need_mongo$need_redis" ] && ! docker info >/dev/null 2>&1; then
    echo "Docker isn't running. Start Docker Desktop, or set MONGO_URI and REDIS_URL in backend/.env." >&2
    exit 1
fi

if [ -n "$need_mongo" ]; then
    # Keep the port the container already has. For a new one, take the first
    # free port from 27017 up: another MongoDB may hold 27017 (e.g. a Homebrew
    # one, which is not a replica set and so can't run the wallet's transactions).
    port=$(docker compose port mongo 27017 2>/dev/null | sed 's/.*://' || true)
    if [ -z "$port" ]; then
        port=27017
        while listening "$port"; do port=$((port + 1)); done
        [ "$port" = 27017 ] || echo "Port 27017 is taken by another MongoDB; starting this project's on $port."
    fi
    MONGO_PORT=$port docker compose up -d --wait mongo
    # The set's only member calls itself localhost:27017, so connect directly.
    export MONGO_URI="mongodb://localhost:$port/?directConnection=true"
fi
[ -z "$need_redis" ] || docker compose up -d --wait redis

exec go run ./cmd/api
