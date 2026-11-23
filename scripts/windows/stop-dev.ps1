# Stops the local development instance started by start-dev.ps1: its two
# runner processes and everything they started, and nothing else.
#
#   powershell -ExecutionPolicy Bypass -File scripts\windows\stop-dev.ps1

. "$PSScriptRoot\common.ps1"

$envFile = Join-Path $RepoRoot "server\dev.local.env"
$pidFile = Join-Path $RepoRoot "server\logs\dev\runners.pid"

if (Test-Path $pidFile) {
    foreach ($id in Get-Content -LiteralPath $pidFile) {
        $p = Get-Process -Id ([int]$id) -ErrorAction SilentlyContinue
        if ($p -and $p.ProcessName -eq "powershell") { Stop-Tree ([int]$id) }
    }
    Remove-Item -LiteralPath $pidFile -Force
}
if (Test-Path $envFile) { Stop-InstanceListeners (Get-Config $envFile) }
Write-Host "dev instance stopped"
