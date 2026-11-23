# Starts a local development instance in the background: PocketBase and the
# engine service on free ports, bound to 127.0.0.1 (the Android emulator
# reaches them at 10.0.2.2). Stop it with stop-dev.ps1.
#
# First run: picks two free ports (netstat) and writes server\dev.local.env,
# then seeds a demo business and writes the demo credentials to
# server\dev-credentials.local.md. Both files are gitignored. Later runs reuse
# them and the data in server\pb_data\dev.
#
#   powershell -ExecutionPolicy Bypass -File scripts\windows\start-dev.ps1

. "$PSScriptRoot\common.ps1"

$envFile = Join-Path $RepoRoot "server\dev.local.env"
$credFile = Join-Path $RepoRoot "server\dev-credentials.local.md"
$pidFile = Join-Path $RepoRoot "server\logs\dev\runners.pid"

if (-not (Test-Path (Join-Path $RepoRoot "server\bin\pocketbase.exe"))) {
    & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $RepoRoot "server\download.ps1")
    if ($LASTEXITCODE -ne 0) { throw "download failed" }
}

if (-not (Test-Path $envFile)) {
    $ports = Find-FreePorts 2
    @(
        "# Local development instance (gitignored). Written by start-dev.ps1.",
        "INSTANCE=dev",
        "PB_PORT=$($ports[0])",
        "ENGINE_PORT=$($ports[1])"
    ) | Set-Content -LiteralPath $envFile -Encoding ASCII
    Write-Host "Chose free ports $($ports[0]) (PocketBase) and $($ports[1]) (engine)"
}
$cfg = Get-Config $envFile

foreach ($port in @($cfg.PbPort, $cfg.EnginePort)) {
    if (Test-PortListening $port) { throw "Port $port is in use. Is the dev instance already running? (stop-dev.ps1)" }
}

New-Item -ItemType Directory -Force $cfg.LogDir | Out-Null
$runners = @()
foreach ($script in @("run-pocketbase.ps1", "run-engine.ps1")) {
    $p = Start-Process -FilePath "powershell.exe" -WindowStyle Hidden -PassThru -ArgumentList @(
        "-NoProfile", "-ExecutionPolicy", "Bypass", "-File",
        "`"$(Join-Path $PSScriptRoot $script)`"", "-EnvFile", "`"$envFile`"")
    $runners += $p.Id
}
$runners | Set-Content -LiteralPath $pidFile -Encoding ASCII

if (-not (Wait-Http "$($cfg.PbUrl)/api/health" 30)) { throw "PocketBase did not come up; see $($cfg.LogDir)" }
if (-not (Wait-Http "$($cfg.EngineUrl)/health" 60)) { throw "Engine did not come up; see $($cfg.LogDir)" }

if (-not (Test-Path $credFile)) {
    & $cfg.Python (Join-Path $RepoRoot "server\seed_dev.py") --pb-exe $cfg.PbExe `
        --data-dir $cfg.DataDir --pb $cfg.PbUrl --engine $cfg.EngineUrl --out $credFile
    if ($LASTEXITCODE -ne 0) { throw "seeding failed" }
}

Write-Host "PocketBase: $($cfg.PbUrl)  (admin UI: $($cfg.PbUrl)/_/)"
Write-Host "Engine:     $($cfg.EngineUrl)"
Write-Host "Emulator:   http://10.0.2.2:$($cfg.PbPort)  and  http://10.0.2.2:$($cfg.EnginePort)"
Write-Host "Accounts:   $credFile"
