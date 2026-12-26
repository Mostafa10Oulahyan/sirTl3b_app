<#
.SYNOPSIS
  Launch SIR TL3B Flutter Web on a custom port, or launch TWO isolated instances
  side-by-side (e.g. Player on :55721 and Owner/Staff on :55722) so you can test
  real-time bookings, staff invitations, and WebRTC voice calls between two accounts.

.EXAMPLE
  # Single instance on default port 55721:
  .\run_dual_roles.ps1

.EXAMPLE
  # Single instance on a custom port:
  .\run_dual_roles.ps1 -Port 55730

.EXAMPLE
  # Two terminals side-by-side (Player on 55721 + Owner on 55722):
  .\run_dual_roles.ps1 -Dual

.EXAMPLE
  # Two terminals on custom ports:
  .\run_dual_roles.ps1 -Dual -PlayerPort 55721 -OwnerPort 55722
#>
param(
  [int]$Port = 55721,
  [switch]$Dual,
  [int]$PlayerPort = 55721,
  [int]$OwnerPort = 55722,
  [string]$Device = ''
)

$ErrorActionPreference = 'Stop'
$AppDir = $PSScriptRoot

if ([string]::IsNullOrWhiteSpace($Device)) {
  $devicesOut = (flutter devices 2>$null | Out-String)
  if ($devicesOut -match '\bchrome\b') {
    $Device = 'chrome'
  } elseif ($devicesOut -match '\bedge\b') {
    $Device = 'edge'
  } else {
    $Device = 'web-server'
  }
}

if (-not $Dual) {
  Write-Host "Starting SIR TL3B ($Device) on http://localhost:$Port ..." -ForegroundColor Green
  Set-Location $AppDir
  flutter run -d $Device --web-port=$Port
  exit $LASTEXITCODE
}

Write-Host "Launching TWO isolated SIR TL3B Flutter Web sessions ($Device):" -ForegroundColor Green
Write-Host "  [1] Player  -> http://localhost:$PlayerPort" -ForegroundColor Cyan
Write-Host "  [2] Owner   -> http://localhost:$OwnerPort" -ForegroundColor Yellow
Write-Host ""
Write-Host "Note: Because each port is a separate browser origin, Clerk & Supabase sessions stay 100% separate." -ForegroundColor DarkGray
Write-Host "Tip: In Clerk Dashboard > Development, make sure localhost is allowed (default)." -ForegroundColor DarkGray

$playerCmd = "Set-Location '$AppDir'; `$Host.UI.RawUI.WindowTitle = 'SIR TL3B - PLAYER (:$PlayerPort)'; flutter run -d $Device --web-port=$PlayerPort"
$ownerCmd  = "Set-Location '$AppDir'; `$Host.UI.RawUI.WindowTitle = 'SIR TL3B - OWNER (:$OwnerPort)'; flutter run -d $Device --web-port=$OwnerPort"

Start-Process powershell -ArgumentList @('-NoExit', '-Command', $playerCmd)
Start-Sleep -Seconds 2
Start-Process powershell -ArgumentList @('-NoExit', '-Command', $ownerCmd)
