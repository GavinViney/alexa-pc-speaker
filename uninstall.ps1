# alexa-pc-speaker -- uninstall
#
# Removes the Scheduled Task, the built binary, and the local config/cache.
# Does NOT touch the Rust toolchain (you probably want it for other things).
# Does NOT touch the build/ source clone (small, lets you rebuild without
# re-cloning). Delete manually if you want it gone.

$ErrorActionPreference = "Stop"
$RepoRoot = $PSScriptRoot
$TaskName = "alexa-pc-speaker"

Write-Host ""
Write-Host "alexa-pc-speaker -- uninstall" -ForegroundColor Cyan
Write-Host ""

# Scheduled task
$Existing = Get-ScheduledTask -TaskName $TaskName -ErrorAction SilentlyContinue
if ($Existing) {
    Write-Host "[1/3] Stopping + removing Scheduled Task '$TaskName'..."
    try { Stop-ScheduledTask -TaskName $TaskName -ErrorAction Stop } catch {}
    Unregister-ScheduledTask -TaskName $TaskName -Confirm:$false
    Write-Host "  Removed." -ForegroundColor Green
} else {
    Write-Host "[1/3] No Scheduled Task '$TaskName' found -- skipping." -ForegroundColor DarkGray
}

# Binary
$Binary = Join-Path $RepoRoot "bin\spotifyd.exe"
if (Test-Path $Binary) {
    Write-Host "[2/3] Deleting binary..."
    Remove-Item $Binary -Force
    Write-Host "  Removed." -ForegroundColor Green
} else {
    Write-Host "[2/3] No binary at bin\spotifyd.exe -- skipping." -ForegroundColor DarkGray
}

# Config + cache
$Config = Join-Path $RepoRoot "spotifyd.toml"
$Cache = Join-Path $RepoRoot "cache"
if ((Test-Path $Config) -or (Test-Path $Cache)) {
    Write-Host "[3/3] Removing config + cache (contains encrypted Spotify credentials)..."
    if (Test-Path $Config) { Remove-Item $Config -Force }
    if (Test-Path $Cache) { Remove-Item $Cache -Recurse -Force }
    Write-Host "  Removed." -ForegroundColor Green
} else {
    Write-Host "[3/3] No config or cache to remove -- skipping." -ForegroundColor DarkGray
}

Write-Host ""
Write-Host "Done. Kept: build/ clone (rebuild without re-cloning), Rust toolchain."
Write-Host "Delete those manually if you want a full clean."
Write-Host ""
