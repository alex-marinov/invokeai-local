#!/usr/bin/env bash
# Quick check that Podman can see your NVIDIA GPU via CDI.
set -euo pipefail

echo "=== CDI specs ==="
if command -v nvidia-ctk >/dev/null 2>&1; then
  nvidia-ctk cdi list || true
else
  echo "nvidia-ctk not found — install NVIDIA Container Toolkit first."
fi

echo ""
echo "=== podman run nvidia-smi ==="
podman run --rm \
  --device nvidia.com/gpu=all \
  --security-opt label=disable \
  docker.io/nvidia/cuda:12.3.1-base-ubuntu22.04 \
  nvidia-smi

echo ""
echo "GPU passthrough looks OK."
