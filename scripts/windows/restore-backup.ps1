# Restores a PocketBase backup (a zip from pb_data\backups) into an instance's
# data directory. The instance must be stopped first. The current data
# directory is kept beside it as <dir>-before-restore-<time>, and its
# backups folder is carried over to the restored one.
#
#   powershell -ExecutionPolicy Bypass -File scripts\windows\restore-backup.ps1 -EnvFile .env -Backup <name>.zip

param(
    [Parameter(Mandatory = $true)][string]$EnvFile,
    [Parameter(Mandatory = $true)][string]$Backup
)

. "$PSScriptRoot\common.ps1"
$cfg = Get-Config (Resolve-RepoPath $EnvFile)

if (Test-PortListening $cfg.PbPort) { throw "PocketBase is running on port $($cfg.PbPort); stop the instance first" }

$zip = if ([System.IO.Path]::IsPathRooted($Backup)) { $Backup } else { Join-Path $cfg.DataDir "backups\$Backup" }
if (-not (Test-Path -LiteralPath $zip)) { throw "Backup not found: $zip" }

$stamp = Get-Date -Format "yyyyMMdd-HHmmss"
$aside = "$($cfg.DataDir)-before-restore-$stamp"
$staging = "$($cfg.DataDir)-restoring-$stamp"

Expand-Archive -LiteralPath $zip -DestinationPath $staging
if (-not (Test-Path (Join-Path $staging "data.db"))) { throw "Not a PocketBase backup (no data.db): $zip" }

Move-Item -LiteralPath $cfg.DataDir -Destination $aside
$oldBackups = Join-Path $aside "backups"
if (Test-Path $oldBackups) { Copy-Item -LiteralPath $oldBackups -Destination (Join-Path $staging "backups") -Recurse }
Move-Item -LiteralPath $staging -Destination $cfg.DataDir

Write-Host "restored $zip"
Write-Host "previous data kept at $aside (delete it once the restore is confirmed)"
