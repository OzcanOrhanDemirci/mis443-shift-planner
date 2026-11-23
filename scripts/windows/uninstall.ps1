# Stops and removes the two \ShiftPlanner\ scheduled tasks and the processes
# they started. Data, backups and logs stay where they are.
# Needs an elevated PowerShell. Touches no other task or service.
#
#   powershell -ExecutionPolicy Bypass -File scripts\windows\uninstall.ps1 [-EnvFile .env]

param([string]$EnvFile = ".env")

. "$PSScriptRoot\common.ps1"

$TaskPath = "\ShiftPlanner\"

foreach ($name in @("Engine", "PocketBase")) {
    $task = Get-ScheduledTask -TaskPath $TaskPath -TaskName $name -ErrorAction SilentlyContinue
    if (-not $task) { Write-Host "no task $TaskPath$name"; continue }
    Stop-ScheduledTask -TaskPath $TaskPath -TaskName $name
    Unregister-ScheduledTask -TaskPath $TaskPath -TaskName $name -Confirm:$false
    Write-Host "removed $TaskPath$name"
}

# Ending a task can leave the servers it started running; stop those too.
$envPath = Resolve-RepoPath $EnvFile
if (Test-Path $envPath) { Stop-InstanceListeners (Get-Config $envPath) }
Write-Host "uninstalled; data in place"
