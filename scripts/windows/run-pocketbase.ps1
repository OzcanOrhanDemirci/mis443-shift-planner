# Runs PocketBase in the foreground until it exits (used by the scheduled
# task and by start-dev.ps1). Applies pending migrations on start.
#
#   powershell -ExecutionPolicy Bypass -File scripts\windows\run-pocketbase.ps1 -EnvFile .env

param([Parameter(Mandatory = $true)][string]$EnvFile)

. "$PSScriptRoot\common.ps1"
$cfg = Get-Config (Resolve-RepoPath $EnvFile)

if (-not (Test-Path $cfg.PbExe)) { throw "PocketBase missing: run server\download.ps1" }
New-Item -ItemType Directory -Force $cfg.LogDir, $cfg.DataDir | Out-Null
Remove-OldLogs $cfg.LogDir

$stamp = Get-Date -Format "yyyyMMdd-HHmmss"
$out = Join-Path $cfg.LogDir "pocketbase-$stamp.log"
$err = Join-Path $cfg.LogDir "pocketbase-$stamp.err.log"

$p = Start-Process -FilePath $cfg.PbExe -NoNewWindow -PassThru -Wait `
    -RedirectStandardOutput $out -RedirectStandardError $err `
    -ArgumentList @("serve", "--http", "$($cfg.BindHost):$($cfg.PbPort)",
        "--dir", "`"$($cfg.DataDir)`"", "--migrationsDir", "`"$($cfg.Migrations)`"")
exit $p.ExitCode
