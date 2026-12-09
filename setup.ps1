# alexa-pc-speaker -- setup
#
# Installs the Rust toolchain if missing, builds spotifyd from source,
# writes a config file, registers a Windows Scheduled Task that runs
# spotifyd at user logon, and starts it.
#
# Run from the repo root:
#   .\setup.ps1                        # interactive -- prompts for device name
#   .\setup.ps1 -DeviceName "Bench"    # non-interactive

param(
    [string]$DeviceName = ""
)

$ErrorActionPreference = "Stop"

$RepoRoot = $PSScriptRoot
$BinDir = Join-Path $RepoRoot "bin"
$BuildDir = Join-Path $RepoRoot "build"
$ConfigPath = Join-Path $RepoRoot "spotifyd.toml"
$TaskName = "alexa-pc-speaker"

Write-Host ""
Write-Host "==============================================" -ForegroundColor Cyan
Write-Host "  alexa-pc-speaker -- setup" -ForegroundColor Cyan
Write-Host "==============================================" -ForegroundColor Cyan
Write-Host ""

# -- 1. Rust toolchain check ------------------------------------------------
Write-Host "[1/6] Checking for Rust toolchain..." -ForegroundColor Yellow
$cargo = Get-Command cargo -ErrorAction SilentlyContinue
if (-not $cargo) {
    Write-Host "  Rust not found. Downloading rustup-init..."
    $rustupInit = Join-Path $env:TEMP "rustup-init.exe"
    Invoke-WebRequest -Uri "https://win.rustup.rs/x86_64" -OutFile $rustupInit
    Write-Host "  Running rustup-init (default settings, no prompts)..."
    & $rustupInit -y --default-toolchain stable --profile minimal
    $env:PATH = "${env:USERPROFILE}\.cargo\bin;${env:PATH}"
    Remove-Item $rustupInit
    Write-Host "  Rust installed." -ForegroundColor Green
} else {
    Write-Host "  Found: $($cargo.Source)" -ForegroundColor Green
}

# -- 2. Clone spotifyd ------------------------------------------------------
Write-Host ""
Write-Host "[2/6] Cloning spotifyd..." -ForegroundColor Yellow
if (-not (Test-Path $BuildDir)) {
    New-Item -ItemType Directory -Path $BuildDir | Out-Null
}
$SpotifydDir = Join-Path $BuildDir "spotifyd"
if (Test-Path $SpotifydDir) {
    Write-Host "  Build dir exists -- pulling latest..."
    Push-Location $SpotifydDir
    & git pull --ff-only
    Pop-Location
} else {
    & git clone --depth 1 https://github.com/Spotifyd/spotifyd.git $SpotifydDir
}
Write-Host "  Spotifyd source ready." -ForegroundColor Green

# -- 3. Build ---------------------------------------------------------------
Write-Host ""
Write-Host "[3/6] Building spotifyd (this takes 20-40 min first time)..." -ForegroundColor Yellow
Push-Location $SpotifydDir
try {
    & cargo build --release --no-default-features --features rodio_backend
    if ($LASTEXITCODE -ne 0) {
        throw "cargo build failed with exit $LASTEXITCODE"
    }
} finally {
    Pop-Location
}

$BuiltBinary = Join-Path $SpotifydDir "target\release\spotifyd.exe"
if (-not (Test-Path $BuiltBinary)) {
    throw "Build completed but $BuiltBinary not found."
}

if (-not (Test-Path $BinDir)) {
    New-Item -ItemType Directory -Path $BinDir | Out-Null
}
$FinalBinary = Join-Path $BinDir "spotifyd.exe"
Copy-Item $BuiltBinary $FinalBinary -Force
Write-Host "  Binary at: $FinalBinary" -ForegroundColor Green

# -- 4. Config --------------------------------------------------------------
Write-Host ""
Write-Host "[4/6] Config..." -ForegroundColor Yellow

if ([string]::IsNullOrWhiteSpace($DeviceName)) {
    $DeviceName = Read-Host "  Device name Alexa will hear (short + speakable, e.g. 'Bench')"
    if ([string]::IsNullOrWhiteSpace($DeviceName)) { $DeviceName = "PC" }
} else {
    Write-Host "  Using supplied device name: $DeviceName"
}

$CacheDir = Join-Path $RepoRoot "cache"
if (-not (Test-Path $CacheDir)) {
    New-Item -ItemType Directory -Path $CacheDir | Out-Null
}

$TemplatePath = Join-Path $RepoRoot "spotifyd.toml.template"
$Template = [System.IO.File]::ReadAllText($TemplatePath, [System.Text.Encoding]::UTF8)
$Config = $Template.Replace("__DEVICE_NAME__", $DeviceName).Replace("__CACHE_PATH__", $CacheDir.Replace('\','/'))
$NoBomUtf8 = New-Object System.Text.UTF8Encoding $false
[System.IO.File]::WriteAllText($ConfigPath, $Config, $NoBomUtf8)
Write-Host "  Wrote: $ConfigPath" -ForegroundColor Green
Write-Host "  Device name: $DeviceName"

# -- 5. Scheduled task ------------------------------------------------------
Write-Host ""
Write-Host "[5/6] Registering Scheduled Task '$TaskName'..." -ForegroundColor Yellow

$Existing = Get-ScheduledTask -TaskName $TaskName -ErrorAction SilentlyContinue
if ($Existing) {
    Write-Host "  Task exists, removing to recreate..."
    Unregister-ScheduledTask -TaskName $TaskName -Confirm:$false
}

$Action = New-ScheduledTaskAction -Execute $FinalBinary -Argument "--config-path `"$ConfigPath`" --no-daemon" -WorkingDirectory $RepoRoot
$Trigger = New-ScheduledTaskTrigger -AtLogOn -User $env:USERNAME
$Settings = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -StartWhenAvailable -Hidden
$Principal = New-ScheduledTaskPrincipal -UserId $env:USERNAME -LogonType Interactive -RunLevel Limited
Register-ScheduledTask -TaskName $TaskName -Action $Action -Trigger $Trigger -Settings $Settings -Principal $Principal | Out-Null
Write-Host "  Task registered (runs hidden at logon as '${env:USERNAME}')." -ForegroundColor Green

# -- 6. Start ---------------------------------------------------------------
Write-Host ""
Write-Host "[6/6] Starting task..." -ForegroundColor Yellow
Start-ScheduledTask -TaskName $TaskName
Start-Sleep -Seconds 3
$Running = (Get-ScheduledTask -TaskName $TaskName).State
Write-Host "  Task state: $Running" -ForegroundColor Green

Write-Host ""
Write-Host "==============================================" -ForegroundColor Cyan
Write-Host "  Done." -ForegroundColor Cyan
Write-Host "==============================================" -ForegroundColor Cyan
Write-Host ""
Write-Host "Next steps:"
Write-Host ""
Write-Host "  1. ONE-TIME SPOTIFY AUTH (new in spotifyd 0.4.x):"
Write-Host "     Stop the running daemon, then authenticate interactively:"
Write-Host "       Stop-ScheduledTask -TaskName '$TaskName'"
Write-Host "       .\bin\spotifyd.exe authenticate --config-path .\spotifyd.toml"
Write-Host "     This opens an OAuth flow and caches credentials to .\cache\"
Write-Host "     Then restart the task:"
Write-Host "       Start-ScheduledTask -TaskName '$TaskName'"
Write-Host ""
Write-Host "  2. Open Spotify on your phone. Device '$DeviceName' should appear in Connect."
Write-Host "  3. Select it, play a track, confirm audio comes from PC."
Write-Host "  4. In the Alexa app, link Spotify under Settings > Music & Podcasts."
Write-Host "  5. Try: 'Alexa, play [anything] on $DeviceName'"
Write-Host ""
Write-Host "To stop:    Stop-ScheduledTask -TaskName '$TaskName'"
Write-Host "To uninstall: .\uninstall.ps1"
Write-Host ""
