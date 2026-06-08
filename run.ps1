# Start InvokeAI with Podman Compose (Windows PowerShell).
# Requires Podman Desktop or Podman CLI with a running podman machine.

$ErrorActionPreference = "Stop"
Set-Location $PSScriptRoot

if (-not (Test-Path .env)) {
    Copy-Item .env.example .env
    Write-Host "Created .env from .env.example — review GPU_DRIVER and paths before continuing."
}

Get-Content .env | ForEach-Object {
    if ($_ -match '^\s*([^#][^=]+)=(.*)$') {
        $name = $matches[1].Trim()
        $value = $matches[2].Trim()
        Set-Item -Path "env:$name" -Value $value
    }
}

$GpuDriver = if ($env:GPU_DRIVER) { $env:GPU_DRIVER } else { "cuda" }
$Service = "invokeai-$GpuDriver"
$Port = if ($env:INVOKEAI_PORT) { $env:INVOKEAI_PORT } else { "9090" }

$HostRoot = if ($env:HOST_INVOKEAI_ROOT) { $env:HOST_INVOKEAI_ROOT } else { Join-Path $PSScriptRoot "invokeai-data" }
if (-not [System.IO.Path]::IsPathRooted($HostRoot)) {
    $HostRoot = Join-Path $PSScriptRoot $HostRoot
}
$env:HOST_INVOKEAI_ROOT = $HostRoot

$HfCache = if ($env:HOST_HF_CACHE) { $env:HOST_HF_CACHE } else { Join-Path $HostRoot ".cache\huggingface" }
if (-not [System.IO.Path]::IsPathRooted($HfCache)) {
    $HfCache = Join-Path $PSScriptRoot $HfCache
}
$env:HOST_HF_CACHE = $HfCache

New-Item -ItemType Directory -Force -Path $HostRoot, $HfCache | Out-Null

$env:COMPOSE_PROFILES = $GpuDriver

Write-Host "Using podman compose (profile: $GpuDriver)"
Write-Host "Starting $Service on port $Port"
Write-Host "Data directory: $HostRoot"

podman compose --profile $GpuDriver up -d $Service
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

Write-Host ""
Write-Host "InvokeAI starting — open http://localhost:$Port"
Write-Host "Follow logs with: podman compose --profile $GpuDriver logs -f $Service"
Write-Host "Stop with: .\stop.ps1"
