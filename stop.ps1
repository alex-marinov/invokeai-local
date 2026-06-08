# Stop the InvokeAI Podman Compose stack (Windows PowerShell).

$ErrorActionPreference = "Stop"
Set-Location $PSScriptRoot

if (Test-Path .env) {
    Get-Content .env | ForEach-Object {
        if ($_ -match '^\s*([^#][^=]+)=(.*)$') {
            Set-Item -Path "env:$($matches[1].Trim())" -Value $matches[2].Trim()
        }
    }
}

$GpuDriver = if ($env:GPU_DRIVER) { $env:GPU_DRIVER } else { "cuda" }
$env:COMPOSE_PROFILES = $GpuDriver

podman compose --profile $GpuDriver down
Write-Host "Stopped InvokeAI ($GpuDriver profile)."
