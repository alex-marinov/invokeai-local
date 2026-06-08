#!/usr/bin/env bash
set -euo pipefail

SCRIPTDIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPTDIR"

if [[ ! -f .env ]]; then
  cp .env.example .env
  echo "Created .env from .env.example — edit HOST_INVOKEAI_ROOT before continuing."
fi

# shellcheck disable=SC1091
source .env 2>/dev/null || true

GPU_DRIVER="${GPU_DRIVER:-cuda}"
SERVICE="invokeai-${GPU_DRIVER}"
PROFILE="${GPU_DRIVER}"

HOST_ROOT="${HOST_INVOKEAI_ROOT:-./invokeai-data}"
if [[ "$HOST_ROOT" != /* ]]; then
  HOST_ROOT="$SCRIPTDIR/$HOST_ROOT"
fi
export HOST_INVOKEAI_ROOT="$HOST_ROOT"
mkdir -p "$HOST_ROOT"

HF_CACHE="${HOST_HF_CACHE:-$HOST_ROOT/.cache/huggingface}"
if [[ "$HF_CACHE" != /* ]]; then
  HF_CACHE="$SCRIPTDIR/$HF_CACHE"
fi
export HOST_HF_CACHE="$HF_CACHE"
mkdir -p "$HF_CACHE"

CONTAINER_UID="${CONTAINER_UID:-$(id -u)}"
export CONTAINER_UID

export COMPOSE_PROFILES="$PROFILE"

INVOKEAI_PORT="${INVOKEAI_PORT:-9090}"
export INVOKEAI_PORT

pick_compose() {
  if command -v podman-compose >/dev/null 2>&1; then
    echo "podman-compose"
  elif podman compose version >/dev/null 2>&1; then
    echo "podman compose"
  else
    echo ""
  fi
}

COMPOSE="$(pick_compose)"

if [[ -n "$COMPOSE" ]]; then
  echo "Using: $COMPOSE"
  echo "Starting $SERVICE (profile: $PROFILE) on port $INVOKEAI_PORT"
  echo "Data directory: $HOST_ROOT"
  # shellcheck disable=SC2086
  $COMPOSE --profile "$PROFILE" up -d "$SERVICE"
  # shellcheck disable=SC2086
  $COMPOSE --profile "$PROFILE" logs -f "$SERVICE"
  exit 0
fi

echo "No compose tool found — falling back to podman run."

PODMAN_ARGS=(
  run --rm -it
  -p "${INVOKEAI_PORT}:9090"
  -v "${HOST_ROOT}:/invokeai"
  -e "INVOKEAI_ROOT=/invokeai"
  -e "CONTAINER_UID=${CONTAINER_UID}"
)

case "$GPU_DRIVER" in
  cuda)
    PODMAN_ARGS+=(
      --device nvidia.com/gpu=all
      --security-opt label=disable
      -v "${SCRIPTDIR}/scripts/wsl-gpu-entrypoint.sh:/scripts/wsl-gpu-entrypoint.sh:ro"
      --entrypoint /bin/sh
    )
    IMAGE="${INVOKEAI_IMAGE:-ghcr.io/invoke-ai/invokeai:latest}"
    echo "Starting $IMAGE on port $INVOKEAI_PORT"
    podman "${PODMAN_ARGS[@]}" "$IMAGE" /scripts/wsl-gpu-entrypoint.sh
    exit 0
    ;;
  rocm)
    PODMAN_ARGS+=(--device /dev/kfd --device /dev/dri)
    [[ -n "${RENDER_GROUP_ID:-}" ]] && PODMAN_ARGS+=(-e "RENDER_GROUP_ID=${RENDER_GROUP_ID}")
    IMAGE="${INVOKEAI_IMAGE:-ghcr.io/invoke-ai/invokeai:main-rocm}"
    ;;
  cpu)
    IMAGE="${INVOKEAI_IMAGE:-ghcr.io/invoke-ai/invokeai:latest}"
    ;;
  *)
    echo "Unknown GPU_DRIVER=$GPU_DRIVER (expected cuda, rocm, or cpu)" >&2
    exit 1
    ;;
esac

echo "Starting $IMAGE on port $INVOKEAI_PORT"
podman "${PODMAN_ARGS[@]}" "$IMAGE"
