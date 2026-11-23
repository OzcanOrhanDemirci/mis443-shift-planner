# Shared helpers for the Windows run scripts. Dot-source it:  . "$PSScriptRoot\common.ps1"
# Windows PowerShell 5.1 compatible; keep this file ASCII.

$ErrorActionPreference = "Stop"
$RepoRoot = (Resolve-Path (Join-Path $PSScriptRoot "..\..")).Path

function Resolve-RepoPath([string]$Path) {
    if ([string]::IsNullOrWhiteSpace($Path)) { return $null }
    if ([System.IO.Path]::IsPathRooted($Path)) { return $Path }
    return (Join-Path $RepoRoot $Path)
}

# Reads KEY=VALUE lines (# comments, blank lines ignored) into a hashtable.
function Read-EnvFile([string]$Path) {
    $vars = @{}
    if (-not (Test-Path -LiteralPath $Path)) { throw "Env file not found: $Path" }
    foreach ($line in Get-Content -LiteralPath $Path -Encoding UTF8) {
        $t = $line.Trim()
        if ($t -eq "" -or $t.StartsWith("#")) { continue }
        $i = $t.IndexOf("=")
        if ($i -lt 1) { continue }
        $key = $t.Substring(0, $i).Trim()
        $val = $t.Substring($i + 1).Trim()
        if ($val.Length -ge 2 -and (($val.StartsWith('"') -and $val.EndsWith('"')) -or ($val.StartsWith("'") -and $val.EndsWith("'")))) {
            $val = $val.Substring(1, $val.Length - 2)
        }
        $vars[$key] = $val
    }
    return $vars
}

# The settings every script needs, with defaults, from an env file.
function Get-Config([string]$EnvFile) {
    $v = Read-EnvFile $EnvFile
    foreach ($k in @("PB_PORT", "ENGINE_PORT")) {
        if (-not $v[$k]) { throw "$k is not set in $EnvFile" }
    }
    $hostAddr = if ($v["BIND_HOST"]) { $v["BIND_HOST"] } else { "127.0.0.1" }
    $python = Resolve-RepoPath $v["PYTHON"]
    if (-not $python) {
        $python = Join-Path $RepoRoot "engine\.venv\Scripts\python.exe"
        if (-not (Test-Path $python)) { $python = Join-Path $RepoRoot ".venv\Scripts\python.exe" }
    }
    $instance = if ($v["INSTANCE"]) { $v["INSTANCE"] } else { "prod" }
    $dataDir = Resolve-RepoPath $v["PB_DATA_DIR"]
    if (-not $dataDir) { $dataDir = Join-Path $RepoRoot "server\pb_data\$instance" }
    $logDir = Resolve-RepoPath $v["LOG_DIR"]
    if (-not $logDir) { $logDir = Join-Path $RepoRoot "server\logs\$instance" }
    return [pscustomobject]@{
        Vars       = $v
        Instance   = $instance
        BindHost   = $hostAddr
        PbPort     = [int]$v["PB_PORT"]
        EnginePort = [int]$v["ENGINE_PORT"]
        PbUrl      = "http://127.0.0.1:$($v["PB_PORT"])"
        EngineUrl  = "http://127.0.0.1:$($v["ENGINE_PORT"])"
        PbExe      = Join-Path $RepoRoot "server\bin\pocketbase.exe"
        Migrations = Join-Path $RepoRoot "server\pb_migrations"
        DataDir    = $dataDir
        LogDir     = $logDir
        Python     = $python
    }
}

# Ports somebody already listens on (any address), from netstat.
function Get-ListeningPorts {
    $ports = @{}
    foreach ($line in (netstat -ano -p tcp) + (netstat -ano -p tcpv6)) {
        if ($line -notmatch "LISTENING") { continue }
        $local = ($line.Trim() -split "\s+")[1]
        $p = $local.Substring($local.LastIndexOf(":") + 1)
        $ports[[int]$p] = $true
    }
    return $ports
}

# First $Count ports in [From, To] that nobody listens on.
function Find-FreePorts([int]$Count, [int]$From = 8190, [int]$To = 8299) {
    $busy = Get-ListeningPorts
    $found = @()
    for ($p = $From; $p -le $To -and $found.Count -lt $Count; $p++) {
        if (-not $busy.ContainsKey($p)) { $found += $p }
    }
    if ($found.Count -lt $Count) { throw "No $Count free ports in $From-$To" }
    return $found
}

function Test-PortListening([int]$Port) {
    return (Get-ListeningPorts).ContainsKey($Port)
}

# Deletes this instance's log files older than $Days days.
function Remove-OldLogs([string]$LogDir, [int]$Days = 30) {
    if (-not (Test-Path $LogDir)) { return }
    $limit = (Get-Date).AddDays(-$Days)
    Get-ChildItem -LiteralPath $LogDir -Filter "*.log" -File |
        Where-Object { $_.LastWriteTime -lt $limit } |
        ForEach-Object { Remove-Item -LiteralPath $_.FullName -Force }
}

function Wait-Http([string]$Url, [int]$Seconds = 30) {
    $deadline = (Get-Date).AddSeconds($Seconds)
    while ((Get-Date) -lt $deadline) {
        try {
            $r = Invoke-WebRequest -Uri $Url -UseBasicParsing -TimeoutSec 2
            if ($r.StatusCode -eq 200) { return $true }
        } catch { }
        Start-Sleep -Milliseconds 300
    }
    return $false
}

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

# Stops whatever listens on this instance's ports, if it is our PocketBase or
# Python; anything else on those ports is left alone and reported.
function Stop-InstanceListeners($Cfg) {
    foreach ($port in @($Cfg.PbPort, $Cfg.EnginePort)) {
        foreach ($conn in Get-NetTCPConnection -LocalPort $port -State Listen -ErrorAction SilentlyContinue) {
            $proc = Get-Process -Id $conn.OwningProcess -ErrorAction SilentlyContinue
            if (-not $proc) { continue }
            if ($proc.ProcessName -eq "pocketbase" -or $proc.ProcessName -eq "python") {
                Stop-Tree ([int]$conn.OwningProcess)
            } else {
                Write-Warning "port $port is held by $($proc.ProcessName) ($($proc.Id)); not ours, left running"
            }
        }
    }
}
