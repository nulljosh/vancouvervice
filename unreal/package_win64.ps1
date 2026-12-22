# Packages the vertical slice as a Development Windows .exe (Win64) via RunUAT BuildCookRun.
# Unreal only packages Windows on Windows: run this on a Windows PC or a rented cloud Windows GPU box
# with UE 5.8 installed and the project copied there (the Mac equivalent is unreal/package.sh).
# Run with the editor CLOSED, same as package.sh.
#
#   $env:UE_ROOT = 'C:\Epic\UE_5.8'
#   $env:VV_PROJECT = 'C:\Unreal\VancouverVice\VancouverVice.uproject'
#   powershell -ExecutionPolicy Bypass -File unreal\package_win64.ps1
#
# Output: VV_ARCHIVE if set, else a Builds\<YYYY-MM-DD> folder next to the project, with VancouverVice.exe
# inside the archived Windows folder. Log: package.log in the same folder.

$ErrorActionPreference = 'Stop'

if (-not $env:UE_ROOT) { throw 'Set UE_ROOT to the UE_5.8 install folder.' }
if (-not $env:VV_PROJECT) { throw 'Set VV_PROJECT to VancouverVice.uproject.' }

$RunUAT = Join-Path $env:UE_ROOT 'Engine\Build\BatchFiles\RunUAT.bat'
$Project = $env:VV_PROJECT
$Date = Get-Date -Format 'yyyy-MM-dd'
$ArchiveDir = if ($env:VV_ARCHIVE) { $env:VV_ARCHIVE } else { Join-Path (Split-Path (Split-Path $Project)) "Builds\$Date" }
$Log = Join-Path $ArchiveDir 'package.log'

# Guard, same idea as package.sh: the cook needs the RAM the editor is holding.
if (Get-Process -Name UnrealEditor -ErrorAction SilentlyContinue) {
    throw 'refusing to package: UnrealEditor is running. Close it first.'
}
if (-not (Test-Path $RunUAT)) { throw "RunUAT not found at $RunUAT" }
if (-not (Test-Path $Project)) { throw "project not found at $Project" }

New-Item -ItemType Directory -Force -Path $ArchiveDir | Out-Null
Write-Output "packaging to $ArchiveDir"
Write-Output "log: $Log"

# Same flags as package.sh, for Win64. -archive writes a runnable, self-contained Windows folder.
# 'Continue' so RunUAT's stderr lines go to the log instead of stopping the script (Windows PowerShell 5.1).
$ErrorActionPreference = 'Continue'
& $RunUAT BuildCookRun `
    "-project=$Project" `
    -platform=Win64 `
    -clientconfig=Development `
    -build -cook -cookincremental -stage -pak -archive "-archivedirectory=$ArchiveDir" `
    -ForceUncompressed `
    -nop4 -utf8output -unattended `
    *> $Log
$Status = $LASTEXITCODE
$ErrorActionPreference = 'Stop'

if ($Status -ne 0) {
    Get-Content $Log -Tail 40
    throw "package FAILED (status $Status), see $Log"
}

Write-Output "packaged: $ArchiveDir (look for VancouverVice.exe in the Windows folder)"
