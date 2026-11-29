#!/bin/bash
cd "$(dirname "$0")" || exit 1
if docker compose version > /dev/null 2>&1; then docker compose down --remove-orphans
else docker-compose down --remove-orphans; fi
