#!/bin/bash
# Start The Frozen North server (Linux / macOS). Usage: ./start.sh [--reconfigure]
cd "$(dirname "$0")" || exit 1

if ! command -v docker > /dev/null 2>&1; then
    echo "Docker is not installed. Install it first: https://docs.docker.com/get-docker/"
    exit 1
fi
if ! docker info > /dev/null 2>&1; then
    echo "Docker is installed but not running (or you lack permission). Start Docker and try again."
    exit 1
fi
if docker compose version > /dev/null 2>&1; then COMPOSE="docker compose"
elif command -v docker-compose > /dev/null 2>&1; then COMPOSE="docker-compose"
else echo "Neither 'docker compose' nor 'docker-compose' was found."; exit 1; fi

if [ ! -f modules/TFN.mod ]; then
    echo "modules/TFN.mod is missing - this bundle looks incomplete."
    exit 1
fi

if [ "$1" = "--reconfigure" ] || [ ! -f config/server.env ]; then
    bash ./setup.sh || exit 1
fi

mkdir -p logs
$COMPOSE up -d || exit 1

port="$(sed -n 's/^TFN_PORT=//p' .env)"
echo
echo "Server starting. Give it a minute, then connect via Direct Connect to <this machine's IP>:${port:-5134}"
echo "Logs: $COMPOSE logs -f     Stop: ./stop.sh"
