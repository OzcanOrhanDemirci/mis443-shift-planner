# Installs the production instance as two Task Scheduler tasks that start at
# boot without anyone signing in: \ShiftPlanner\PocketBase and
# \ShiftPlanner\Engine. They run as the installing user with the S4U logon
# (no stored password, no admin rights at run time) and restart on failure.
# Needs an elevated PowerShell. Touches no other task or service.
#
#   powershell -ExecutionPolicy Bypass -File scripts\windows\install.ps1 [-EnvFile .env] [-Start]

param(
    [string]$EnvFile = ".env",
    [switch]$Start
)

. "$PSScriptRoot\common.ps1"

$TaskPath = "\ShiftPlanner\"

$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole(
    [Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $isAdmin) { throw "Run this from an elevated PowerShell (Run as administrator)." }

$envPath = Resolve-RepoPath $EnvFile
$cfg = Get-Config $envPath
if ($cfg.Instance -ne "prod") { throw "INSTANCE in $envPath is '$($cfg.Instance)'; the scheduled tasks are for prod" }
if (-not (Test-Path $cfg.PbExe)) { throw "PocketBase missing: run server\download.ps1" }
if (-not (Test-Path $cfg.Python)) { throw "Python venv missing: $($cfg.Python)" }
foreach ($port in @($cfg.PbPort, $cfg.EnginePort)) {
    if (Test-PortListening $port) { throw "Port $port is already in use; pick another in $envPath" }
}

$user = "$env:USERDOMAIN\$env:USERNAME"
$principal = New-ScheduledTaskPrincipal -UserId $user -LogonType S4U -RunLevel Limited
$trigger = New-ScheduledTaskTrigger -AtStartup
$settings = New-ScheduledTaskSettingsSet -StartWhenAvailable -AllowStartIfOnBatteries `
    -DontStopIfGoingOnBatteries -ExecutionTimeLimit ([TimeSpan]::Zero) `
    -RestartCount 999 -RestartInterval (New-TimeSpan -Minutes 1) -MultipleInstances IgnoreNew

foreach ($t in @(@{ Name = "PocketBase"; Script = "run-pocketbase.ps1" },
                 @{ Name = "Engine"; Script = "run-engine.ps1" })) {
    $argLine = "-NoProfile -NonInteractive -ExecutionPolicy Bypass -File " +
        "`"$(Join-Path $PSScriptRoot $t.Script)`" -EnvFile `"$envPath`""
    $action = New-ScheduledTaskAction -Execute "powershell.exe" -Argument $argLine -WorkingDirectory $RepoRoot
    Register-ScheduledTask -TaskPath $TaskPath -TaskName $t.Name -Action $action -Trigger $trigger `
        -Principal $principal -Settings $settings -Force `
        -Description "Shift planner $($t.Name) (repo: $RepoRoot)" | Out-Null
    Write-Host "registered $TaskPath$($t.Name) as $user"
}

if ($Start) {
    Start-ScheduledTask -TaskPath $TaskPath -TaskName "PocketBase"
    Start-ScheduledTask -TaskPath $TaskPath -TaskName "Engine"
    if (-not (Wait-Http "$($cfg.PbUrl)/api/health" 30)) { throw "PocketBase did not come up; see $($cfg.LogDir)" }
    if (-not (Wait-Http "$($cfg.EngineUrl)/health" 60)) { throw "Engine did not come up; see $($cfg.LogDir)" }
    Write-Host "running: PocketBase $($cfg.PbUrl), engine $($cfg.EngineUrl)"
}
