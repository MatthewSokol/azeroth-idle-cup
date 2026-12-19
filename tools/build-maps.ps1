# Builds every spot map from tools/spot-maps.json and the spot list in AzerothIdleCup.lua:
#   docs/maps/<id>.svg            one map per spot, for GitHub
#   docs/MAPS.md                  gallery of all the maps
#   AzerothIdleCup-*/SpotMaps.lua   the same data, for the in-game map window
# Run it from anywhere: powershell -ExecutionPolicy Bypass -File tools/build-maps.ps1

$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
$inv = [Globalization.CultureInfo]::InvariantCulture
$utf8 = New-Object Text.UTF8Encoding($false)

function N($v) { ([double]$v).ToString('0.##', $inv) }
function Esc($s) { $s.Replace('&', '&amp;').Replace('<', '&lt;').Replace('>', '&gt;') }
function Save($path, $text) { [IO.File]::WriteAllText($path, $text.Replace("`r`n", "`n"), $utf8) }

$data = Get-Content (Join-Path $root 'tools/spot-maps.json') -Raw -Encoding UTF8 | ConvertFrom-Json
$lua = [IO.File]::ReadAllText((Join-Path $root 'AzerothIdleCup-Forever/AzerothIdleCup.lua')).Replace("`r`n", "`n")

# The spot list comes from AzerothIdleCup.lua, so a spot can't be added without a map.
$spots = @()
$pattern = '\{ id = "([^"]+)", name = "([^"]+)", city = "([^"]+)", faction = "([^"]+)",(?: only = "[^"]+",)? kind = "([^"]+)"[^\n]*\n(?:\s+bandNames = \{([^}]*)\},\n)?(?:\s+desc = "([^\n]*)",\n)?\s+hint = "([^\n]*)" \},'
foreach ($m in [regex]::Matches($lua, $pattern)) {
  $bands = @()
  if ($m.Groups[6].Success) { $bands = @([regex]::Matches($m.Groups[6].Value, '"([^"]+)"') | ForEach-Object { $_.Groups[1].Value }) }
  $spots += [pscustomobject]@{ id = $m.Groups[1].Value; name = $m.Groups[2].Value; city = $m.Groups[3].Value; faction = $m.Groups[4].Value; kind = $m.Groups[5].Value; bands = $bands; desc = $m.Groups[7].Value; hint = $m.Groups[8].Value; soon = ($m.Value -match 'soon = true') }
}
if ($spots.Count -eq 0) { throw 'No spots found in AzerothIdleCup.lua' }
foreach ($s in $spots) {
  if (-not $data.routes.($s.id)) { throw "Spot $($s.id) has no route in spot-maps.json" }
  if (-not $data.cities.($s.city)) { throw "Spot $($s.id) is in unknown city $($s.city)" }
}
foreach ($p in $data.routes.PSObject.Properties) {
  if (-not ($spots | Where-Object { $_.id -eq $p.Name })) { throw "Route $($p.Name) has no spot in AzerothIdleCup.lua" }
}

# Calibrated rings come straight from the preset in AzerothIdleCup.lua.
function SurveyBounds($preset) {
  $line = [regex]::Match($lua, '\{ name = "' + $preset + '", kind = "rings"[^\n]*').Value
  if (-not $line) { throw "No preset named $preset" }
  $out = @()
  foreach ($key in 'stone', 'inner', 'middle', 'outer') {
    $b = [regex]::Match($line, $key + '=\{((?:\{ang=[^}]+\}(?:, )?)+)\}')
    if ($b.Success) {
      $samples = @([regex]::Matches($b.Groups[1].Value, 'ang=(-?[\d.]+), r=([\d.]+)') | ForEach-Object {
          , @([double]::Parse($_.Groups[1].Value, $inv), [double]::Parse($_.Groups[2].Value, $inv)) })
      $out += , ([pscustomobject]@{ key = $key; samples = $samples })
    }
  }
  $out
}

# Loop checkpoints in percent of the city map. An oval is walked clockwise from the top. An out-and-back
# route is a "line" from pin A to pin B instead.
function LoopPoints($route) {
  if ($route.line) { return @($route.line | ForEach-Object { , @([double]$_[0], [double]$_[1]) }) }
  if ($route.loop) { return @($route.loop | ForEach-Object { , @([double]$_[0], [double]$_[1]) }) }
  $o = $route.oval
  $pts = @()
  for ($i = 0; $i -lt [int]$o[4]; $i++) {
    $a = -[Math]::PI / 2 + 2 * [Math]::PI * $i / [int]$o[4]
    $pts += , @([Math]::Round([double]$o[0] + [double]$o[2] * [Math]::Cos($a), 1), [Math]::Round([double]$o[1] + [double]$o[3] * [Math]::Sin($a), 1))
  }
  return $pts
}

# Warns about a route that strays outside its city's outline, which usually means a typo.
function InOutlines($city, $x, $y) {
  foreach ($poly in $city.outlines) {
    $inside = $false
    $j = $poly.Count - 1
    for ($i = 0; $i -lt $poly.Count; $i++) {
      $a = $poly[$i]; $c = $poly[$j]
      if ((($a[1] -gt $y) -ne ($c[1] -gt $y)) -and ($x -lt ($c[0] - $a[0]) * ($y - $a[1]) / ($c[1] - $a[1]) + $a[0])) { $inside = -not $inside }
      $j = $i
    }
    if ($inside) { return $true }
  }
  return $false
}
foreach ($s in $spots) {
  $route = $data.routes.($s.id)
  if ($route.loop -or $route.oval -or $route.line) {
    foreach ($p in (LoopPoints $route)) {
      if (-not (InOutlines $data.cities.($s.city) $p[0] $p[1])) { Write-Warning "$($s.id): checkpoint $($p[0]),$($p[1]) is outside the $($s.city) outline" }
    }
  }
}

$COLOR = @{ Horde = '#e8604c'; Alliance = '#5aa2f0'; both = '#b58cf0' }
$CW = 540; $CH = 360; $CX = 20; $CY = 60  # city panel, 3:2 like the game's maps
$DW = 280; $DH = 360; $DX = 580; $DY = 60 # detail panel

function Svg($s) {
  $route = $data.routes.($s.id)
  $city = $data.cities.($s.city)
  $color = $COLOR[$s.faction]
  $survey = [bool]$route.survey
  $b = New-Object Text.StringBuilder
  [void]$b.Append("<svg xmlns=`"http://www.w3.org/2000/svg`" viewBox=`"0 0 880 460`" width=`"880`" height=`"460`" font-family=`"Segoe UI, Helvetica, Arial, sans-serif`">`n")
  [void]$b.Append("<title>$(Esc $s.name) map</title>`n<rect width=`"880`" height=`"460`" rx=`"10`" fill=`"#171b24`"/>`n")
  [void]$b.Append("<text x=`"20`" y=`"36`" font-size=`"22`" font-weight=`"600`" fill=`"#f2f4f8`">$(Esc $s.name)</text>`n")
  [void]$b.Append("<text x=`"860`" y=`"34`" font-size=`"13`" text-anchor=`"end`" fill=`"#aab3c5`">$(Esc $s.city)  |  /aic map $($s.id)</text>`n")

  # City panel
  [void]$b.Append("<rect x=`"$CX`" y=`"$CY`" width=`"$CW`" height=`"$CH`" rx=`"6`" fill=`"#10131a`"/>`n")
  foreach ($outline in $city.outlines) {
    $pts = ($outline | ForEach-Object { "$(N ($CX + $_[0] / 100 * $CW)),$(N ($CY + $_[1] / 100 * $CH))" }) -join ' '
    [void]$b.Append("<polygon points=`"$pts`" fill=`"#2a3140`" stroke=`"#4c5668`" stroke-width=`"1.5`" stroke-linejoin=`"round`"/>`n")
  }
  foreach ($l in $city.landmarks) {
    [void]$b.Append("<text x=`"$(N ($CX + $l[1] / 100 * $CW))`" y=`"$(N ($CY + $l[2] / 100 * $CH))`" font-size=`"11`" text-anchor=`"middle`" fill=`"#8f9ab0`">$(Esc $l[0])</text>`n")
  }
  if ($survey) {
    $px = $CX + $route.survey.center[0] / 100 * $CW; $py = $CY + $route.survey.center[1] / 100 * $CH
    [void]$b.Append("<circle cx=`"$(N $px)`" cy=`"$(N $py)`" r=`"7`" fill=`"$color`" fill-opacity=`"0.35`" stroke=`"$color`" stroke-width=`"2.5`"/>`n")
  }
  elseif ($route.ring) {
    $px = $CX + $route.ring.center[0] / 100 * $CW; $py = $CY + $route.ring.center[1] / 100 * $CH
    $r = $route.ring.radii[-1] / 100 * $CW
    [void]$b.Append("<circle cx=`"$(N $px)`" cy=`"$(N $py)`" r=`"$(N $r)`" fill=`"$color`" fill-opacity=`"0.25`" stroke=`"$color`" stroke-width=`"2.5`"/>`n")
  }
  elseif ($route.outback) {
    $pts = (LoopPoints $route | ForEach-Object { "$(N ($CX + $_[0] / 100 * $CW)),$(N ($CY + $_[1] / 100 * $CH))" }) -join ' '
    [void]$b.Append("<polyline points=`"$pts`" fill=`"none`" stroke=`"$color`" stroke-width=`"4`" stroke-linecap=`"round`" stroke-linejoin=`"round`"/>`n")
  }
  else {
    $pts = (LoopPoints $route | ForEach-Object { "$(N ($CX + $_[0] / 100 * $CW)),$(N ($CY + $_[1] / 100 * $CH))" }) -join ' '
    [void]$b.Append("<polygon points=`"$pts`" fill=`"$color`" fill-opacity=`"0.25`" stroke=`"$color`" stroke-width=`"2.5`" stroke-linejoin=`"round`"/>`n")
  }

  # Detail panel, zoomed to the route with equal scale on both axes
  [void]$b.Append("<rect x=`"$DX`" y=`"$DY`" width=`"$DW`" height=`"$DH`" rx=`"6`" fill=`"#10131a`"/>`n")
  $shapes = @()
  $caption = ''
  if ($survey) {
    foreach ($bound in (SurveyBounds $route.survey.preset)) {
      $shapes += , @($bound.samples | ForEach-Object { , @((-$_[1] * [Math]::Cos($_[0])), (-$_[1] * [Math]::Sin($_[0]))) })
    }
    $caption = ($s.bands -join ', ') + ' (to scale, north up)'
  }
  elseif ($route.ring) {
    foreach ($radius in $route.ring.radii) {
      $poly = @()
      for ($i = 0; $i -lt 48; $i++) { $a = 2 * [Math]::PI * $i / 48; $poly += , @((3 * $radius * [Math]::Cos($a)), (3 * $radius * [Math]::Sin($a))) }
      $shapes += , $poly
    }
    $caption = ($s.bands -join ', ') + ' (not to scale)'
  }
  else {
    $shapes += , @(LoopPoints $route | ForEach-Object { , @((3 * $_[0]), (2 * $_[1])) })
    $caption = if ($route.outback) { 'Out and back: A to B and back to A' } else { "$(@(LoopPoints $route).Count) checkpoints, either direction" }
  }
  $all = @($shapes | ForEach-Object { $_ })
  $minU = ($all | ForEach-Object { $_[0] } | Measure-Object -Minimum).Minimum
  $maxU = ($all | ForEach-Object { $_[0] } | Measure-Object -Maximum).Maximum
  $minV = ($all | ForEach-Object { $_[1] } | Measure-Object -Minimum).Minimum
  $maxV = ($all | ForEach-Object { $_[1] } | Measure-Object -Maximum).Maximum
  $scale = [Math]::Min(($DW - 70) / ($maxU - $minU), ($DH - 100) / ($maxV - $minV))
  $ox = $DX + $DW / 2 - $scale * ($minU + $maxU) / 2
  $oy = $DY + ($DH - 30) / 2 - $scale * ($minV + $maxV) / 2
  if ($s.kind -eq 'rings') {
    for ($i = $shapes.Count - 1; $i -ge 0; $i--) {
      $pts = ($shapes[$i] | ForEach-Object { "$(N ($ox + $scale * $_[0])),$(N ($oy + $scale * $_[1]))" }) -join ' '
      $fill = if ($i -eq 0) { 'fill="#10131a"' } else { "fill=`"$color`" fill-opacity=`"0.18`"" }
      [void]$b.Append("<polygon points=`"$pts`" $fill stroke=`"$color`" stroke-width=`"2`" stroke-linejoin=`"round`"/>`n")
    }
  }
  else {
    $pts = ($shapes[0] | ForEach-Object { "$(N ($ox + $scale * $_[0])),$(N ($oy + $scale * $_[1]))" }) -join ' '
    if ($route.outback) {
      [void]$b.Append("<polyline points=`"$pts`" fill=`"none`" stroke=`"$color`" stroke-opacity=`"0.35`" stroke-width=`"28`" stroke-linecap=`"round`" stroke-linejoin=`"round`"/>`n")
      [void]$b.Append("<polyline points=`"$pts`" fill=`"none`" stroke=`"$color`" stroke-width=`"2.5`" stroke-linejoin=`"round`"/>`n")
    }
    else {
      [void]$b.Append("<polygon points=`"$pts`" fill=`"$color`" fill-opacity=`"0.12`" stroke=`"$color`" stroke-width=`"2.5`" stroke-linejoin=`"round`"/>`n")
    }
    $i = 0
    $last = @($shapes[0]).Count
    foreach ($p in $shapes[0]) {
      $i++
      if ($route.outback -and $i -ne 1 -and $i -ne $last) { continue }
      $label = if ($route.outback) { if ($i -eq 1) { 'A' } else { 'B' } } else { $i }
      $x = N ($ox + $scale * $p[0]); $y = N ($oy + $scale * $p[1])
      [void]$b.Append("<circle cx=`"$x`" cy=`"$y`" r=`"10`" fill=`"$color`"/><text x=`"$x`" y=`"$(N ($oy + $scale * $p[1] + 4))`" font-size=`"12`" font-weight=`"700`" text-anchor=`"middle`" fill=`"#10131a`">$label</text>`n")
    }
  }
  if ($survey) {
    $len = 10 * $scale; $bx = $DX + 18; $by = $DY + $DH - 42
    [void]$b.Append("<line x1=`"$bx`" y1=`"$by`" x2=`"$(N ($bx + $len))`" y2=`"$by`" stroke=`"#d8dde8`" stroke-width=`"2`"/><text x=`"$bx`" y=`"$($by - 6)`" font-size=`"11`" fill=`"#d8dde8`">10 yards</text>`n")
  }
  [void]$b.Append("<text x=`"$($DX + $DW / 2)`" y=`"$($DY + $DH - 14)`" font-size=`"12`" text-anchor=`"middle`" fill=`"#aab3c5`">$(Esc $caption)</text>`n")

  $status = if ($survey) { 'Rings calibrated in game on Classic Era. City outline is a hand-traced sketch.' } else { 'Traced from the city map, minimap and guard paths. Not calibrated or run in game yet.' }
  [void]$b.Append("<text x=`"20`" y=`"446`" font-size=`"12`" fill=`"#8f9ab0`">$status</text>`n</svg>`n")
  $b.ToString()
}

New-Item -ItemType Directory -Force (Join-Path $root 'docs/maps') | Out-Null
# Unshipped spots (soon = true) keep their route data for the addon's tests but get no public map.
$shipped = @($spots | Where-Object { -not $_.soon })
foreach ($s in $shipped) { Save (Join-Path $root "docs/maps/$($s.id).svg") (Svg $s) }
foreach ($s in ($spots | Where-Object { $_.soon })) { $old = Join-Path $root "docs/maps/$($s.id).svg"; if (Test-Path $old) { Remove-Item $old } }

# Gallery
$md = New-Object Text.StringBuilder
[void]$md.Append("# Lap spot maps`n`nA map of all $($shipped.Count) lap spots. In game, type ``/aic map <id>`` to see the same route over the game's own city map, with your position on it.`n`n")
[void]$md.Append("**Org500, Grommash Dash, Fountain Derby and Bank Fountain are measured in game.** Every other route is traced on the Classic city maps and checked against the game's minimap tiles, city guard patrol paths and NPC positions, but not yet run in game. City outlines are simplified, and Blizzard's map art is not included.`n`n")
[void]$md.Append("These routes also supply the estimated tracks that count laps until a spot is calibrated. WoW Forever gets converted copies of the Stormwind routes, because its Stormwind map includes the harbor. The maps below show the Classic layout.`n`nThese files are generated by ``tools/build-maps.ps1``, so edit ``tools/spot-maps.json`` instead of the maps.`n")
# How a lap counts, in the same words the addon uses (LapRule in AzerothIdleCup.lua), for the default settings.
function LapRule($s) {
  if ($s.kind -eq 'rings' -and $s.bands.Count -gt 1) {
    return "A lap is one full circle round the middle, either way round. It counts as the tightest lap zone that made up at least 10% of it: five sections in $($s.bands[1]) and one in $($s.bands[0]) make $(if ($s.bands[0] -match "^[AEIOUaeiou]") { "an" } else { "a" }) $($s.bands[0]) lap."
  }
  if ($data.routes.($s.id).outback) {
    return "A lap is out and back: from pin A to pin B and back to A (or B to A and back). Anywhere up to about 35 yards either side of the line between the pins counts. Stepping off it starts the lap over."
  }
  if ($data.routes.($s.id).checkpoints) {
    return "A lap is running past every pin in order, either way round, and back to the first one. Anywhere up to about 35 yards either side of the line between the pins counts, so any line along the street works."
  }
  "A lap is one full circle round the middle of the loop, either way round, staying within about 20 yards of the pins."
}
$lastCity = ''
foreach ($s in $shipped) {
  if ($s.city -ne $lastCity) { $lastCity = $s.city; [void]$md.Append("`n## $($s.city)`n") }
  $note = $data.routes.($s.id).note
  [void]$md.Append("`n### $($s.name)`n`n![$($s.name) map](maps/$($s.id).svg)`n`n")
  if ($s.desc) { [void]$md.Append("$($s.desc)`n`n") }
  [void]$md.Append("**Lap:** $(LapRule $s)`n`nId: ``$($s.id)``. **To calibrate:** $($s.hint)`n")
  if ($note) { [void]$md.Append("`n**Note:** $note`n") }
}
Save (Join-Path $root 'docs/MAPS.md') $md.ToString()

# In-game data, one file per client. Routes are traced on the Classic Era city maps. WoW Forever lays some
# cities out differently, so a city's "foreverTransform" converts its
# positions to the Forever map: [[a, b, c], [d, e, f]] gives x' = a*x + b*y + c and y' = d*x + e*y + f.
function Transform($t, $p) {
  if (-not $t) { return @([double]$p[0], [double]$p[1]) }
  @(([double]$t[0][0] * $p[0] + [double]$t[0][1] * $p[1] + [double]$t[0][2]), ([double]$t[1][0] * $p[0] + [double]$t[1][1] * $p[1] + [double]$t[1][2]))
}
# How a transform scales distances, in percent of the map's width (maps are 3:2).
function TransformScale($t) {
  if (-not $t) { return 1 }
  $kx = [Math]::Sqrt([Math]::Pow([double]$t[0][0], 2) + [Math]::Pow([double]$t[1][0] * 2 / 3, 2))
  $ky = 1.5 * [Math]::Sqrt([Math]::Pow([double]$t[0][1], 2) + [Math]::Pow([double]$t[1][1] * 2 / 3, 2))
  ($kx + $ky) / 2
}
function SpotMapsLua($client) {
  $l = New-Object Text.StringBuilder
  [void]$l.Append("-- Generated by tools/build-maps.ps1 from tools/spot-maps.json for $client. Edit that file, not this one.`n-- Positions are percent of the city map; radii are percent of the map's width.`nlocal _, ns = ...`n`nns.SPOT_MAPS = {`n  cities = {`n")
  foreach ($c in $data.cities.PSObject.Properties) {
    $map = [int]$c.Value.$client
    if ($map -eq 0) { continue }
    $t = if ($client -eq 'forever') { $c.Value.foreverTransform } else { $null }
    $outlines = ($c.Value.outlines | ForEach-Object { '{' + (($_ | ForEach-Object { $q = Transform $t $_; "{$(N $q[0]),$(N $q[1])}" }) -join ',') + '}' }) -join ', '
    [void]$l.Append("    [`"$($c.Name)`"] = { map = $map, outlines = { $outlines } },`n")
  }
  [void]$l.Append("  },`n  routes = {`n")
  foreach ($s in $spots) {
    $city = $data.cities.($s.city)
    if ([int]$city.$client -eq 0) { continue }
    $t = if ($client -eq 'forever') { $city.foreverTransform } else { $null }
    $r = $data.routes.($s.id)
    if ($r.survey) {
      $c0 = Transform $t $r.survey.center
      $bounds = (SurveyBounds $r.survey.preset | ForEach-Object { "$($_.key)={" + (($_.samples | ForEach-Object { "{ang=$($_[0].ToString('0.####', $inv)), r=$(N $_[1])}" }) -join ', ') + '}' }) -join ', '
      [void]$l.Append("    [`"$($s.id)`"] = { center = {$(N $c0[0]),$(N $c0[1])}, survey = { $bounds } },`n")
    }
    elseif ($r.ring) {
      $c0 = Transform $t $r.ring.center; $k = TransformScale $t
      [void]$l.Append("    [`"$($s.id)`"] = { center = {$(N $c0[0]),$(N $c0[1])}, radii = {$(($r.ring.radii | ForEach-Object { N ($_ * $k) }) -join ',')} },`n")
    }
    else {
      $checkpoints = if ($r.checkpoints) { ', checkpoints = true' } elseif ($r.outback) { ', outback = true' } else { '' }
      $center = ''
      if ($r.center) { $c0 = Transform $t $r.center; $center = ", center = {$(N $c0[0]),$(N $c0[1])}" }
      [void]$l.Append("    [`"$($s.id)`"] = { points = {$((LoopPoints $r | ForEach-Object { $q = Transform $t $_; "{$(N $q[0]),$(N $q[1])}" }) -join ',')}$checkpoints$center },`n")
    }
  }
  [void]$l.Append("  },`n}`n")
  $l.ToString()
}
Save (Join-Path $root 'AzerothIdleCup-Forever/SpotMaps.lua') (SpotMapsLua 'forever')

"Built $($shipped.Count) maps"
