# Daily PocketBase backup with 7-day retention.
# RUN BY OZCAN ONLY (plan 0.7a); usually installed as a daily scheduled task:
#   Register-ScheduledTask -TaskName vardiya-backup -Action (New-ScheduledTaskAction
#     -Execute powershell.exe -Argument "-File `"$PSCommandPath`"") `
#     -Trigger (New-ScheduledTaskTrigger -Daily -At 03:30)

$ErrorActionPreference = "Stop"
$RepoRoot = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$PbData = Join-Path $RepoRoot "pocketbase\pb_data"
$BackupDir = Join-Path $PbData "backups"

# Step 1: zip a consistent snapshot of pb_data (PocketBase is stopped briefly
# in production; for a running instance prefer its built-in backup API).
$stamp = Get-Date -Format "yyyyMMdd-HHmm"
$zip = Join-Path $BackupDir "pb_$stamp.zip"
New-Item -ItemType Directory -Force -Path $BackupDir | Out-Null
Compress-Archive -Path (Join-Path $PbData "*") -DestinationPath $zip -Force
Write-Host "backup -> $zip"

# Step 2: retention - keep the newest 7.
Get-ChildItem $BackupDir -Filter "pb_*.zip" | Sort-Object LastWriteTime -Descending |
    Select-Object -Skip 7 | Remove-Item -Force
Write-Host "retention applied (7 copies)"

# RESTORE (tested once during installation, see docs/deploy.md):
#   Expand-Archive pb_<stamp>.zip -DestinationPath $PbData -Force
#   then start PocketBase and verify a plan loads.
