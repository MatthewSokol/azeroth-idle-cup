# Copies the addon into the game's AddOns folders, overwriting the installed copy.
#   powershell -ExecutionPolicy Bypass -File ./install.ps1
# WoW Forever only (Classic Era support was dropped in 1.0.0). It fails if Forever isn't installed. Pass -WowRoot if the game is somewhere else.
param(
    [ValidateSet("Both", "Forever")]
    [string]$Client = "Forever",
    [string]$WowRoot = "C:\Program Files (x86)\World of Warcraft"
)

$clients = @(
    @{ Name = "Forever"; Folder = "AzerothIdleCup-Forever"; Game = "_forever_" }
)
$installed = 0
foreach ($c in $clients) {
    if ($Client -ne "Both" -and $Client -ne $c.Name) { continue }
    $addons = Join-Path $WowRoot "$($c.Game)\Interface\AddOns"
    if (-not (Test-Path $addons)) {
        Write-Warning "Skipped $($c.Name): no AddOns folder at $addons"
        continue
    }
    $dst = Join-Path $addons $c.Folder
    New-Item -ItemType Directory -Force $dst | Out-Null
    Copy-Item -Path (Join-Path (Join-Path $PSScriptRoot $c.Folder) "*") -Destination $dst -Recurse -Force
    Write-Host "Installed $($c.Folder) to $dst"
    $installed++
}
if ($installed -eq 0) { Write-Error "Nothing installed."; exit 1 }
