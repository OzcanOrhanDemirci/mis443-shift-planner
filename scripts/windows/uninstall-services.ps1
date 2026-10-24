# Removes the vardiya-* scheduled tasks (never touches anything else).
# RUN BY OZCAN ONLY (plan 0.7a).

param([switch]$WhatIf)

$ErrorActionPreference = "Continue"

foreach ($name in @("vardiya-pocketbase", "vardiya-engine")) {
    if (Get-ScheduledTask -TaskName $name -ErrorAction SilentlyContinue) {
        Unregister-ScheduledTask -TaskName $name -Confirm:$false -WhatIf:$WhatIf
        Write-Host "removed task $name"
    } else {
        Write-Host "task $name not found (nothing to do)"
    }
}
