# Installs the PocketBase + engine services via Task Scheduler
# (autostart at logon, plan SS13 / SS20-11 default: Task Scheduler).
#
# RUN BY OZCAN ONLY - the agent never executes installation steps (SS0.7a).
# Every step is annotated; dry-run with -WhatIf is supported.
#
# Usage:
#   .\install-services.ps1 -PbPort 8090 -EnginePort 8000
#   .\install-services.ps1 -WhatIf     (preview only)

param(
    [int]$PbPort = 8090,
    [int]$EnginePort = 8000,
    [string]$UserName = $env:USERNAME,
    [switch]$WhatIf
)

$ErrorActionPreference = "Stop"
$RepoRoot = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)

# Step 1: sanity - PocketBase binary and engine venv must exist.
$pbExe = Join-Path $RepoRoot "pocketbase\pocketbase.exe"
$venvPython = Join-Path $RepoRoot "engine\.venv\Scripts\python.exe"
foreach ($p in @($pbExe, $venvPython)) {
    if (-not (Test-Path $p)) { throw "missing $p - run the earlier install steps first" }
}

# Step 2: check the chosen ports are free (netstat), else prompt to change.
# Port choice is an installation-day measurement task (docs/deploy.md).
foreach ($port in @($PbPort, $EnginePort)) {
    $used = netstat -ano | Select-String ":$port\s+.*LISTENING"
    if ($used) { Write-Warning "port $port is already in use:`n$used" }
}

# Step 3: create the PocketBase scheduled task (runs at logon).
$pbAction = New-ScheduledTaskAction -Execute $pbExe `
    -Argument "serve --http=127.0.0.1:$PbPort" `
    -WorkingDirectory (Split-Path -Parent $pbExe)
# Step 4: create the engine scheduled task (uvicorn from the project venv).
$engineAction = New-ScheduledTaskAction -Execute $venvPython `
    -Argument "-m uvicorn app:app --host 127.0.0.1 --port $EnginePort --app-dir `"$RepoRoot\service`"" `
    -WorkingDirectory $RepoRoot

$trigger = New-ScheduledTaskTrigger -AtLogOn -User $UserName
$settings = New-ScheduledTaskSettingsSet -RestartCount 3 -RestartInterval (New-TimeSpan -Minutes 1) `
    -ExecutionTimeLimit (New-TimeSpan -Days 3650) -AllowStartIfOnBatteries

# IMPORTANT: service names are prefixed "vardiya-" so we never collide with
# any existing service (notably anything named cloudflared - plan SS13).
foreach ($task in @(
    @{ Name = "vardiya-pocketbase"; Action = $pbAction },
    @{ Name = "vardiya-engine";     Action = $engineAction }
)) {
    if (Get-ScheduledTask -TaskName $task.Name -ErrorAction SilentlyContinue) {
        Write-Host "task $($task.Name) already exists - skipping (uninstall first)"
        continue
    }
    Register-ScheduledTask -TaskName $task.Name -Action $task.Action `
        -Trigger $trigger -Settings $settings -User $UserName -WhatIf:$WhatIf
    Write-Host "registered task $($task.Name)"
}

Write-Host "Done. Start manually with: Start-ScheduledTask vardiya-pocketbase, vardiya-engine"
Write-Host "(Smoke test the endpoints from deploy.md before connecting the app.)"
