# Stops the local development instance started by start-dev.ps1: its two
# runner processes and everything they started, and nothing else.
#
#   powershell -ExecutionPolicy Bypass -File scripts\windows\stop-dev.ps1

. "$PSScriptRoot\common.ps1"

$envFile = Join-Path $RepoRoot "server\dev.local.env"
$pidFile = Join-Path $RepoRoot "server\logs\dev\runners.pid"

# A process and all its descendants, children first.
function Stop-Tree([int]$ProcessId) {
    $children = Get-CimInstance Win32_Process -Filter "ParentProcessId = $ProcessId"
    foreach ($c in $children) { Stop-Tree ([int]$c.ProcessId) }
    $p = Get-Process -Id $ProcessId -ErrorAction SilentlyContinue
    if ($p) {
        Stop-Process -Id $ProcessId -Force -ErrorAction SilentlyContinue
        if ($p.ProcessName -ne "conhost") { Write-Host "stopped $($p.ProcessName) ($ProcessId)" }
    }
}

if (Test-Path $pidFile) {
    foreach ($id in Get-Content -LiteralPath $pidFile) {
        $p = Get-Process -Id ([int]$id) -ErrorAction SilentlyContinue
        if ($p -and $p.ProcessName -eq "powershell") { Stop-Tree ([int]$id) }
    }
    Remove-Item -LiteralPath $pidFile -Force
}

# Anything still listening on the dev ports must be our own binaries.
if (Test-Path $envFile) {
    $cfg = Get-Config $envFile
    foreach ($port in @($cfg.PbPort, $cfg.EnginePort)) {
        foreach ($conn in Get-NetTCPConnection -LocalPort $port -State Listen -ErrorAction SilentlyContinue) {
            $proc = Get-Process -Id $conn.OwningProcess -ErrorAction SilentlyContinue
            if ($proc -and ($proc.ProcessName -eq "pocketbase" -or $proc.ProcessName -eq "python")) {
                Stop-Tree ([int]$conn.OwningProcess)
            }
        }
    }
}
Write-Host "dev instance stopped"
