# Creates a SEPARATE Cloudflare tunnel config + scheduled task for the
# vardiya subdomains (vardiya.<domain> -> PocketBase, vardiya-api.<domain>
# -> engine). It never reads, edits or stops the machine's existing
# cloudflared services (plan SS13).
#
# RUN BY OZCAN ONLY (plan 0.7a). Prereqs: domain on Cloudflare,
# cloudflared.exe available (existing binary is fine), tunnel token.
#
# Usage:
#   .\install-tunnel.ps1 -Domain ozcanorhandemirci.com -TunnelToken <token>

param(
    [Parameter(Mandatory = $true)][string]$Domain,
    [Parameter(Mandatory = $true)][string]$TunnelToken,
    [int]$PbPort = 8090,
    [int]$EnginePort = 8000,
    [string]$Cloudflared = "cloudflared",
    [switch]$WhatIf
)

$ErrorActionPreference = "Stop"

# Step 1: isolated config directory for THIS project only.
$ConfigDir = Join-Path $env:USERPROFILE ".cloudflared-vardiya"
New-Item -ItemType Directory -Force -Path $ConfigDir | Out-Null

# Step 2: token-based tunnel - credentials stay inside Cloudflare's token;
# no cert.pem is copied or moved from any existing cloudflared setup.
$cmd = "$Cloudflared tunnel --no-autoupdate run --token $TunnelToken"

# Step 3: scheduled task with a distinct name (vardiya-tunnel).
$action = New-ScheduledTaskAction -Execute "powershell.exe" `
    -Argument "-NoProfile -WindowStyle Hidden -Command `$env:TUNNEL_TOKEN='$TunnelToken'; $Cloudflared tunnel run --token `$TUNNEL_TOKEN"
$trigger = New-ScheduledTaskTrigger -AtLogOn -User $env:USERNAME
$settings = New-ScheduledTaskSettingsSet -RestartCount 3 `
    -RestartInterval (New-TimeSpan -Minutes 1) -AllowStartIfOnBatteries

if (Get-ScheduledTask -TaskName "vardiya-tunnel" -ErrorAction SilentlyContinue) {
    Write-Host "task vardiya-tunnel exists - skipping"
} else {
    Register-ScheduledTask -TaskName "vardiya-tunnel" -Action $action `
        -Trigger $trigger -Settings $settings -WhatIf:$WhatIf
    Write-Host "registered vardiya-tunnel"
}

Write-Host "Next (manual, Cloudflare dashboard): map $Domain hostnames:"
Write-Host "  vardiya.$Domain      -> http://127.0.0.1:$PbPort"
Write-Host "  vardiya-api.$Domain  -> http://127.0.0.1:$EnginePort"
