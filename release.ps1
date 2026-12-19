# Builds the CurseForge upload (WoW Forever only; Classic Era support was dropped in 1.0.0):
#   dist\AzerothIdleCup-Forever-<version>.zip
# It holds one top-level addon folder (its files plus LICENSE), so unzipping it into Interface\AddOns installs it.
# The version comes from the .toc. Zip entries use forward slashes, which Compress-Archive
# on Windows PowerShell 5.1 doesn't, and are dated 00:00 UTC of today, like the commits, so the zip doesn't show
# when you worked. Build from a clean checkout of the release commit.
$ErrorActionPreference = "Stop"
Add-Type -AssemblyName System.IO.Compression, System.IO.Compression.FileSystem

$root = $PSScriptRoot
$folders = @("AzerothIdleCup-Forever")

$version = $null
foreach ($f in $folders) {
    $toc = Get-Content (Join-Path $root "$f\$f.toc")
    $v = ($toc | Where-Object { $_ -match '^## Version:\s*(.+)$' } | ForEach-Object { $Matches[1].Trim() }) | Select-Object -First 1
    if (-not $v) { throw "No '## Version:' line in $f.toc" }
    if ($version -and $v -ne $version) { throw "The .toc versions differ: $version and $v" }
    $version = $v
}

$dist = Join-Path $root "dist"
New-Item -ItemType Directory -Force $dist | Out-Null
$stamp = [DateTimeOffset]::new([DateTime]::UtcNow.Date, [TimeSpan]::Zero)

foreach ($f in $folders) {
    $src = Join-Path $root $f
    $zipPath = Join-Path $dist "$f-$version.zip"
    if (Test-Path $zipPath) { Remove-Item $zipPath -Force }
    # Dev-only files (between #@do-not-package@ and #@end-do-not-package@ in the .toc, like DemoShots.lua) stay out.
    $tocText = [System.IO.File]::ReadAllText((Join-Path $src "$f.toc"))
    $devBlock = [regex]::Matches($tocText, "(?ms)^#@do-not-package@\r?\n(.*?)^#@end-do-not-package@\r?\n?")
    $devFiles = @($devBlock | ForEach-Object { $_.Groups[1].Value -split "\r?\n" } | Where-Object { $_.Trim() } | ForEach-Object { $_.Trim() })
    $files = @(Get-ChildItem $src -Recurse -File | Where-Object { $devFiles -notcontains $_.Name } | ForEach-Object {
        @{ Path = $_.FullName; Entry = "$f/" + $_.FullName.Substring($src.Length + 1).Replace('\', '/') }
    })
    $files += @{ Path = (Join-Path $root "LICENSE"); Entry = "$f/LICENSE" }

    $zip = [System.IO.Compression.ZipFile]::Open($zipPath, [System.IO.Compression.ZipArchiveMode]::Create)
    try {
        foreach ($file in $files) {
            $entry = $zip.CreateEntry($file.Entry, [System.IO.Compression.CompressionLevel]::Optimal)
            $entry.LastWriteTime = $stamp
            $out = $entry.Open()
            if ($file.Entry -like "*.toc") {
                # The packaged .toc without its dev-only block.
                $bytes = [System.Text.Encoding]::UTF8.GetBytes([regex]::Replace([System.IO.File]::ReadAllText($file.Path), "(?ms)^#@do-not-package@\r?\n.*?^#@end-do-not-package@\r?\n?", ""))
                try { $out.Write($bytes, 0, $bytes.Length) } finally { $out.Dispose() }
                continue
            }
            $in = [System.IO.File]::OpenRead($file.Path)
            try { $in.CopyTo($out) } finally { $in.Dispose(); $out.Dispose() }
        }
    } finally { $zip.Dispose() }
    Write-Host "Built $zipPath ($($files.Count) files)"
}
