#!/bin/sh
# WSL/Podman Desktop: gcc -lcuda needs libcuda.so (not just libcuda.so.1).
# Create a dev linker symlink inside the container before starting InvokeAI.
if [ -d /usr/lib/wsl/drivers ]; then
  for driver_dir in /usr/lib/wsl/drivers/*/; do
    if [ -e "${driver_dir}libcuda.so.1" ] && [ ! -e "${driver_dir}libcuda.so" ]; then
      ln -sf libcuda.so.1 "${driver_dir}libcuda.so"
    fi
  done
fi
exec invokeai-web "$@"
