#!/usr/bin/env bash
set -euo pipefail

SCRIPTDIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPTDIR"

# shellcheck disable=SC1091
source .env 2>/dev/null || true
GPU_DRIVER="${GPU_DRIVER:-cuda}"
PROFILE="${GPU_DRIVER}"
export COMPOSE_PROFILES="$PROFILE"

if command -v podman-compose >/dev/null 2>&1; then
  podman-compose --profile "$PROFILE" down
elif podman compose version >/dev/null 2>&1; then
  podman compose --profile "$PROFILE" down
else
  echo "No compose tool found. Stop the container manually: podman ps"
  exit 1
fi

echo "Stopped InvokeAI ($PROFILE profile)."
