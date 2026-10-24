# Downloads the pinned PocketBase binary and verifies its SHA256.
# Run by Ozcan during installation (plan 0.7a - the agent never runs it).
#
# Usage:  .\download.ps1 [-Version 0.40.5]

param(
    [string]$Version = "0.40.5"
)

$ErrorActionPreference = "Stop"

# SHA256 of pocketbase v0.40.5 windows_amd64.zip - VERIFY against the
# official checksums at https://github.com/pocketbase/pocketbase/releases
# before first use; replace if the version changes.
$ExpectedSha256 = "REPLACE_WITH_OFFICIAL_SHA256"

$url = "https://github.com/pocketbase/pocketbase/releases/download/v$Version/pocketbase_$($Version)_windows_amd64.zip"
$zip = Join-Path $PSScriptRoot "pb_$Version.zip"

Write-Host "Downloading PocketBase v$Version ..."
Invoke-WebRequest -Uri $url -OutFile $zip

$hash = (Get-FileHash -Path $zip -Algorithm SHA256).Hash.ToLowerInvariant()
if ($ExpectedSha256 -eq "replace_with_official_sha256") {
    Write-Warning "Expected SHA256 not pinned yet. Downloaded hash: $hash"
    Write-Warning "Compare it with the official checksum, then pin it in this script."
} elseif ($hash -ne $ExpectedSha256.ToLowerInvariant()) {
    throw "SHA256 mismatch! expected $ExpectedSha256, got $hash"
}

Expand-Archive -Path $zip -DestinationPath $PSScriptRoot -Force
Remove-Item $zip
Write-Host "OK: pocketbase.exe v$Version ready in $PSScriptRoot"
