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
    # Mark it as a dev build (a release zip has no such line). Chat logging's one-time upgrade reads it.
    $dev = (git -C $PSScriptRoot describe --tags --always --dirty 2>$null)
    if (-not $dev) { $dev = "dev" }
    $toc = Join-Path $dst "$($c.Folder).toc"
    $lines = Get-Content $toc | Where-Object { $_ -notmatch '^## X-Dev-Build:' }
    $out = @()
    foreach ($l in $lines) { $out += $l; if ($l -match '^## Version:') { $out += "## X-Dev-Build: $dev" } }
    [IO.File]::WriteAllLines($toc, [string[]]$out)  # no byte-order mark: the game reads the first line as-is
    Write-Host "Installed $($c.Folder) to $dst"
    $installed++
}
if ($installed -eq 0) { Write-Error "Nothing installed."; exit 1 }
