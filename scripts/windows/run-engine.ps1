# Runs the engine service (FastAPI under uvicorn) in the foreground until it
# exits (used by the scheduled task and by start-dev.ps1). Every variable in
# the env file reaches the service's environment; the LLM key lives only there.
#
#   powershell -ExecutionPolicy Bypass -File scripts\windows\run-engine.ps1 -EnvFile .env

param([Parameter(Mandatory = $true)][string]$EnvFile)

. "$PSScriptRoot\common.ps1"
$cfg = Get-Config (Resolve-RepoPath $EnvFile)

if (-not (Test-Path $cfg.Python)) { throw "Python venv missing: $($cfg.Python)" }
New-Item -ItemType Directory -Force $cfg.LogDir | Out-Null
Remove-OldLogs $cfg.LogDir

foreach ($k in $cfg.Vars.Keys) { Set-Item -Path "Env:$k" -Value $cfg.Vars[$k] }
$env:PB_URL = $cfg.PbUrl
$env:PYTHONIOENCODING = "utf-8"

$stamp = Get-Date -Format "yyyyMMdd-HHmmss"
$out = Join-Path $cfg.LogDir "engine-$stamp.log"
$err = Join-Path $cfg.LogDir "engine-$stamp.err.log"
$serviceDir = Join-Path $RepoRoot "service"

# --no-access-log: request lines could carry ids; tokens are never logged
$p = Start-Process -FilePath $cfg.Python -NoNewWindow -PassThru -Wait `
    -WorkingDirectory $serviceDir `
    -RedirectStandardOutput $out -RedirectStandardError $err `
    -ArgumentList @("-m", "uvicorn", "app:app", "--app-dir", "`"$serviceDir`"",
        "--host", $cfg.BindHost, "--port", $cfg.EnginePort, "--no-access-log")
exit $p.ExitCode
