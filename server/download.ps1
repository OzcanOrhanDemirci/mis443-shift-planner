# Downloads the pinned PocketBase release for Windows and verifies its SHA256.
#
# Usage:  powershell -ExecutionPolicy Bypass -File server\download.ps1
#
# The binary lands in server\bin\pocketbase.exe (gitignored). To move to a
# newer patch release, change $Version and $Sha256 together; the hash is the
# "digest" GitHub lists for pocketbase_<version>_windows_amd64.zip on the
# release page (also in that release's checksums.txt).

$ErrorActionPreference = "Stop"

$Version = "0.40.6"
$Sha256 = "33a2a1d255cadded77346fc7f5de37dca21ba4bad0d9cae0235a50b3b703d6d9"

$binDir = Join-Path $PSScriptRoot "bin"
$exe = Join-Path $binDir "pocketbase.exe"
$stamp = Join-Path $binDir "VERSION"

if ((Test-Path $exe) -and (Test-Path $stamp) -and ((Get-Content $stamp -Raw).Trim() -eq $Version)) {
    Write-Host "PocketBase v$Version already present in $binDir"
    exit 0
}

New-Item -ItemType Directory -Force $binDir | Out-Null
$name = "pocketbase_$($Version)_windows_amd64.zip"
$url = "https://github.com/pocketbase/pocketbase/releases/download/v$Version/$name"
$zip = Join-Path ([System.IO.Path]::GetTempPath()) $name

Write-Host "Downloading PocketBase v$Version"
$ProgressPreference = "SilentlyContinue"
Invoke-WebRequest -Uri $url -OutFile $zip -UseBasicParsing

$actual = (Get-FileHash -Path $zip -Algorithm SHA256).Hash.ToLowerInvariant()
if ($actual -ne $Sha256) {
    Remove-Item -LiteralPath $zip -Force
    throw "SHA256 mismatch for $name (expected $Sha256, got $actual)"
}

$tmp = Join-Path ([System.IO.Path]::GetTempPath()) "pocketbase_$Version"
if (Test-Path $tmp) { Remove-Item -LiteralPath $tmp -Recurse -Force }
Expand-Archive -LiteralPath $zip -DestinationPath $tmp
Copy-Item -LiteralPath (Join-Path $tmp "pocketbase.exe") -Destination $exe -Force
Remove-Item -LiteralPath $tmp -Recurse -Force
Remove-Item -LiteralPath $zip -Force
Set-Content -LiteralPath $stamp -Value $Version -Encoding ascii

Write-Host "OK: $exe (v$Version, SHA256 verified)"
