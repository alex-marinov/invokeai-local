# InvokeAI Local (Podman)



Thin wrapper to run [InvokeAI](https://github.com/invoke-ai/InvokeAI) with **Podman** instead of Docker. Uses the official images from `ghcr.io/invoke-ai/invokeai` — no local build required.



Based on the upstream [docker/](https://github.com/invoke-ai/InvokeAI/tree/main/docker) layout, adapted for Podman CDI GPU passthrough.



## Prerequisites



- **Podman** 4.x+ (Linux, WSL2, or [Podman Desktop](https://podman-desktop.io/) on Windows)

- **NVIDIA GPU** (optional): [NVIDIA Container Toolkit](https://docs.nvidia.com/datacenter/cloud-native/container-toolkit/latest/install-guide.html) + CDI spec inside the Podman host

- **Windows**: Podman Desktop with a WSL2-backed machine, or Podman inside WSL2 ([GPU setup](https://podman-desktop.io/docs/podman/gpu))



## Quick start



### Linux / WSL2



```bash

cd invokeai-local

cp .env.example .env

# Edit .env — set HOST_INVOKEAI_ROOT to an absolute path, e.g. /home/you/invokeai-data



chmod +x run.sh stop.sh scripts/verify-gpu.sh

./scripts/verify-gpu.sh   # optional: confirm GPU works

./run.sh

```



### Windows (PowerShell + Podman Desktop)



Podman Desktop is the simplest path: it runs a WSL2 Podman machine and exposes `podman` in PowerShell.



```powershell

cd C:\repos\invokeai-local

copy .env.example .env

# Edit .env — see "First run on Windows" below if you do not have GPU/CDI set up yet



.\run.ps1

```



Or run compose directly (after creating `.env`):



```powershell

# Creates data dirs automatically via compose create_host_path

podman compose --profile cpu up -d invokeai-cpu    # no GPU required

podman compose --profile cuda up -d invokeai-cuda  # after GPU/CDI setup

```



Open **http://localhost:9090**, install models in the Model Manager, then generate.



Stop:



```powershell

.\stop.ps1

# or: podman compose --profile cpu down

```



## First run on Windows



If `podman compose up` fails, it is usually one of these:



| Error | Cause | Fix |

|-------|--------|-----|

| `statfs .../.cache/huggingface: no such file or directory` | Old compose default mounted `~/.cache/huggingface`, which did not exist | Use current `compose.yml` (cache lives under `invokeai-data/`) or run `.\run.ps1`, which creates dirs |

| `statfs .../invokeai-data: no such file or directory` | Data directory missing | Run `.\run.ps1` or `mkdir invokeai-data` |

| `unresolvable CDI devices nvidia.com/gpu=all` | NVIDIA CDI not configured in the Podman machine | Use CPU for now (`GPU_DRIVER=cpu` in `.env`) or complete [GPU setup](#gpu-setup-nvidia--one-time) inside WSL |

| `bind: address already in use` on `:9090` | Port taken by another container or app | `podman compose down`, change `INVOKEAI_PORT` in `.env`, or stop the other process |

| Both cuda and cpu containers start | Compose profiles overlap | Always pass a profile **and** service name: `podman compose --profile cpu up -d invokeai-cpu` |



**Recommended first run without GPU setup:**



```powershell

copy .env.example .env

# In .env set:

#   GPU_DRIVER=cpu

#   COMPOSE_PROFILES=cpu

.\run.ps1

```



Once CDI is configured, switch back to `GPU_DRIVER=cuda` and `COMPOSE_PROFILES=cuda`.



### Paths on Windows



Podman Desktop translates Windows paths to WSL paths (e.g. `C:\repos\...` → `/mnt/c/repos/...`). You do **not** need to hand-edit WSL paths when using relative `./invokeai-data` — `run.ps1` and compose handle it.



For WSL-native workflows, clone or `cd` into the repo from WSL and use Linux absolute paths in `.env`:



```bash

HOST_INVOKEAI_ROOT=/home/you/invokeai-data

```



## Configuration



Copy `.env.example` to `.env`:



| Variable | Description |

|----------|-------------|

| `HOST_INVOKEAI_ROOT` | Host directory for models, outputs, config |

| `HOST_HF_CACHE` | Hugging Face download cache (default: `<HOST_INVOKEAI_ROOT>/.cache/huggingface`) |

| `INVOKEAI_PORT` | Web UI port (default `9090`) |

| `GPU_DRIVER` | `cuda` (default), `rocm`, or `cpu` |

| `COMPOSE_PROFILES` | Must match `GPU_DRIVER` — tells compose which service to start |

| `CONTAINER_UID` | Host UID so container-created files are owned by you (Linux/WSL) |

| `HUGGINGFACE_TOKEN` | Optional, for gated Hugging Face models |

| `RENDER_GROUP_ID` | ROCm only — from `getent group render` |



Compose services are profile-gated (`cuda`, `cpu`, `rocm`). Plain `podman compose up` starts nothing unless `COMPOSE_PROFILES` is set in `.env`.



## GPU setup (NVIDIA / one-time)

Your Windows driver is fine if `nvidia-smi` works in PowerShell. The **Podman machine** (Fedora WSL VM) also needs the NVIDIA Container Toolkit and a CDI spec — that is what causes `unresolvable CDI devices nvidia.com/gpu=all`.

### Windows + Podman Desktop (one-time)

From PowerShell, open a shell in the Podman machine:

```powershell
podman machine ssh
```

Run these commands **inside the Podman machine** (not PowerShell):

```bash
curl -s -L https://nvidia.github.io/libnvidia-container/stable/rpm/nvidia-container-toolkit.repo | \
  sudo tee /etc/yum.repos.d/nvidia-container-toolkit.repo

sudo yum install -y nvidia-container-toolkit
sudo nvidia-ctk cdi generate --output=/etc/cdi/nvidia.yaml
nvidia-ctk cdi list
exit
```

Verify from PowerShell:

```powershell
podman run --rm --device nvidia.com/gpu=all --security-opt label=disable `
  docker.io/nvidia/cuda:12.3.1-base-ubuntu22.04 nvidia-smi
```

You should see your RTX 4090 listed. Then start InvokeAI with CUDA:

```powershell
# In .env: GPU_DRIVER=cuda  and  COMPOSE_PROFILES=cuda
podman compose --profile cuda up -d invokeai-cuda
```

If you change GPU drivers or MIG settings later, regenerate CDI inside the Podman machine:

```bash
sudo nvidia-ctk cdi generate --output=/etc/cdi/nvidia.yaml
```

See [Podman Desktop GPU docs](https://podman-desktop.io/docs/podman/gpu) for troubleshooting (e.g. `Failed to initialize NVML` → regenerate CDI and restart the Podman machine).

**WSL note:** On Podman Desktop, InvokeAI may crash with `cannot find -lcuda` at startup. The `invokeai-cuda` service uses `scripts/wsl-gpu-entrypoint.sh` to create the missing `libcuda.so` symlink inside the container before starting — no host changes needed.

### Linux / native WSL

Install the [NVIDIA Container Toolkit](https://docs.nvidia.com/datacenter/cloud-native/container-toolkit/latest/install-guide.html) for your distro, then:

```bash
sudo nvidia-ctk cdi generate --output=/etc/cdi/nvidia.yaml
nvidia-ctk cdi list
./scripts/verify-gpu.sh
```



### Compose and GPU



This repo uses CDI (`devices: nvidia.com/gpu=all`) instead of Docker's `deploy.resources.reservations.devices`.



If the GPU is not visible inside the container when using compose:



1. Prefer **`podman-compose`** (Python package) over `podman compose` — some versions of the Docker Compose plugin silently ignore CDI devices ([podman#28436](https://github.com/containers/podman/issues/28436)).

2. Or use the **`podman run` fallback** built into `run.sh` when no compose tool is installed.



## Commands



```bash

./run.sh              # start (Linux/WSL)

./stop.sh             # stop compose stack

```



```powershell

.\run.ps1             # start (Windows PowerShell)

.\stop.ps1            # stop

```



### CPU only



Set in `.env`:



```bash

GPU_DRIVER=cpu

COMPOSE_PROFILES=cpu

```



### AMD ROCm



Set in `.env`:



```bash

GPU_DRIVER=rocm

COMPOSE_PROFILES=rocm

RENDER_GROUP_ID=<from getent group render>

```



## Multi-user mode



InvokeAI 6.12+ supports shared servers with per-user logins, private boards, and an admin role for model management. Full docs: [Multi-User Guide](https://invoke.ai/features/multi-user-mode/user-guide/).



1. **Start InvokeAI once** (single-user) so it creates `invokeai-data/invokeai.yaml`:



   ```powershell

   .\run.ps1

   ```



   Wait until the UI loads at http://localhost:9090, then stop:



   ```powershell

   .\stop.ps1

   ```



2. **Enable multi-user** — edit `invokeai-data/invokeai.yaml` and add:



   ```yaml

   multiuser: true

   ```



   To allow other machines on your LAN (not the public internet):



   ```yaml

   host: 0.0.0.0

   ```



   See `invokeai.yaml.example` for a copy-paste template.



3. **Restart** the container:



   ```powershell

   .\run.ps1

   ```



4. **First visit** — you will see the **Administrator Setup** dialog. Create the admin account (email, display name, password).



5. **Add users** — log in as admin → person icon (bottom left) → **User Management** → **Create User**.



**Roles (summary):**



- **Administrator** — install models, manage users, view/manage all queues and content.

- **Regular user** — generate images, workflows, boards; cannot install models or manage other users.



Generation jobs from all users share one queue (first-come, first-served). Other users' prompts are redacted in the queue view.



## Data layout



Models and outputs live under `HOST_INVOKEAI_ROOT` (default `./invokeai-data`). This directory is gitignored.



```

invokeai-data/

  invokeai.yaml          # server config (multi-user, host, etc.)

  models/

  outputs/

  databases/

  .cache/huggingface/    # HF download cache

```



## Upstream reference



- [InvokeAI docker README](https://github.com/invoke-ai/InvokeAI/tree/main/docker)

- [InvokeAI configuration](https://invoke.ai/configuration/invokeai-yaml/)

- [Multi-User Guide](https://invoke.ai/features/multi-user-mode/user-guide/)

- Official image: `ghcr.io/invoke-ai/invokeai:latest` (CUDA), `ghcr.io/invoke-ai/invokeai:main-rocm` (AMD)



## Why a separate repo?



InvokeAI's Dockerfile uses BuildKit-only features (`COPY --link`) that do not build cleanly on Podman, and their compose file uses Docker-specific GPU syntax. This repo keeps a Podman-native compose file and run scripts without forking InvokeAI.

