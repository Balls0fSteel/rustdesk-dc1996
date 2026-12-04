# Installs (or with -Restore, removes) the slide-to-connect patch on an installed RustDesk.
# The patch swaps data\app.so, the compiled Flutter UI, for one built from the same
# release plus the slide-to-connect dialog. Nothing else in the install changes.
param(
    [switch]$Restore,
    [string]$InstallDir
)

$ErrorActionPreference = 'Stop'
$here = Split-Path -Parent $MyInvocation.MyCommand.Path

function Stop-WithPause([int]$code) {
    Write-Host ''
    Read-Host 'Press Enter to close' | Out-Null
    exit $code
}

function Fail([string]$message) {
    Write-Host ''
    Write-Host $message -ForegroundColor Red
    Stop-WithPause 1
}

$identity = [Security.Principal.WindowsIdentity]::GetCurrent()
$isAdmin = (New-Object Security.Principal.WindowsPrincipal($identity)).IsInRole(
    [Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $isAdmin) {
    $argList = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "`"$($MyInvocation.MyCommand.Path)`"")
    if ($Restore) { $argList += '-Restore' }
    if ($InstallDir) { $argList += @('-InstallDir', "`"$InstallDir`"") }
    try {
        # -Wait keeps the self-extracting patcher from deleting these files while we run.
        $p = Start-Process powershell.exe -Verb RunAs -Wait -PassThru -ArgumentList $argList
        exit $p.ExitCode
    } catch {
        Fail 'Administrator rights are needed to change files in the RustDesk install folder.'
    }
}

function Find-InstallDir {
    $keys = @(
        'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\RustDesk',
        'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\RustDesk'
    )
    foreach ($key in $keys) {
        $loc = (Get-ItemProperty -Path $key -Name InstallLocation -ErrorAction SilentlyContinue).InstallLocation
        if ($loc) {
            $loc = $loc.Trim('"')
            if (Test-Path (Join-Path $loc 'rustdesk.exe')) { return $loc }
        }
    }
    $default = Join-Path $env:ProgramFiles 'RustDesk'
    if (Test-Path (Join-Path $default 'rustdesk.exe')) { return $default }
    return $null
}

Write-Host 'RustDesk slide-to-connect patch'
Write-Host '==============================='

if (-not $InstallDir) { $InstallDir = Find-InstallDir }
if (-not $InstallDir) {
    $InstallDir = (Read-Host 'RustDesk install folder not found. Enter the folder that holds rustdesk.exe').Trim('"')
}
$exe = Join-Path $InstallDir 'rustdesk.exe'
$target = Join-Path $InstallDir 'data\app.so'
$backup = "$target.orig"
if (-not (Test-Path $exe) -or -not (Test-Path $target)) {
    Fail "No installed RustDesk found in '$InstallDir'. The portable RustDesk cannot be patched; install it first."
}
Write-Host "RustDesk folder: $InstallDir"

$patched = Join-Path $here 'app.so'
$expected = (Get-Content (Join-Path $here 'target-version.txt') -Raw).Trim()
$installed = (Get-Item $exe).VersionInfo.ProductVersion
Write-Host "Installed version: $installed"

function Close-RustDeskWindows {
    # The service, server and tray processes do not load app.so and must keep running.
    $procs = @(Get-CimInstance Win32_Process -Filter "Name='rustdesk.exe'" |
        Where-Object { $_.CommandLine -notmatch '--service|--server|--tray' })
    if ($procs.Count -eq 0) { return }
    $answer = Read-Host 'RustDesk windows are open and must close, ending any open sessions. Close them now? [Y/n]'
    if ($answer -and $answer -notmatch '^[Yy]') { Fail 'Cancelled. Nothing was changed.' }
    foreach ($proc in $procs) { Stop-Process -Id $proc.ProcessId -Force -ErrorAction SilentlyContinue }
    Start-Sleep -Seconds 2
}

$versionMatches = $installed -match ('^' + [regex]::Escape($expected) + '(\+|$)')

if ($Restore) {
    if (-not $versionMatches) {
        Fail "This is the restore for RustDesk $expected, and RustDesk $installed is installed. An update already replaced the patched file."
    }
    if (-not (Test-Path $backup)) { Fail 'No backup (data\app.so.orig) found: RustDesk is not patched.' }
    Close-RustDeskWindows
    try {
        Copy-Item -Path $backup -Destination $target -Force
        Remove-Item -Path $backup -Force
    } catch {
        Fail "Could not restore app.so: $($_.Exception.Message)"
    }
    Write-Host ''
    Write-Host 'Restored the original RustDesk. Start RustDesk again from the Start menu.' -ForegroundColor Green
    Stop-WithPause 0
}

if (-not $versionMatches) {
    Fail "This patch is for RustDesk $expected only, and RustDesk $installed is installed. Get the patch built for $installed."
}

$patchedHash = (Get-FileHash $patched -Algorithm SHA256).Hash
if ((Get-FileHash $target -Algorithm SHA256).Hash -eq $patchedHash) {
    Write-Host ''
    Write-Host 'RustDesk is already patched.' -ForegroundColor Green
    Stop-WithPause 0
}

Close-RustDeskWindows
try {
    Copy-Item -Path $target -Destination $backup -Force
    Copy-Item -Path $patched -Destination $target -Force
} catch {
    Fail "Could not replace app.so: $($_.Exception.Message)"
}
if ((Get-FileHash $target -Algorithm SHA256).Hash -ne $patchedHash) {
    Copy-Item -Path $backup -Destination $target -Force
    Fail 'The copied file does not match the patch. The original was put back.'
}

Write-Host ''
Write-Host 'Patched. Start RustDesk again from the Start menu.' -ForegroundColor Green
Write-Host 'Connecting to a device with a saved password now asks you to slide to connect.'
Write-Host 'To undo, run restore.cmd. A RustDesk update replaces the patch; patch the new version again.'
Stop-WithPause 0
