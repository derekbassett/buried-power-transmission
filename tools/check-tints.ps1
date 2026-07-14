#requires -Version 7
# Color gate: parses manhole-shared.lua and asserts the four tints are correct.
# - ring_tint reads bright yellow (high R, high G, low B)
# - each plate tint is brighter than its historical baseline, hue preserved
# Exits non-zero on any failure. Run before AND after editing the Lua (red/green).
Set-StrictMode -Version Latest
$root = Split-Path -Parent $PSScriptRoot
$lua  = Get-Content (Join-Path $root 'manhole-shared.lua') -Raw

# \btint has a word boundary only for the plain "tint =" fields, NOT inside
# "ring_tint" (underscore is a word char), so these two patterns don't overlap.
$rx = '\{\s*r\s*=\s*([0-9.]+)\s*,\s*g\s*=\s*([0-9.]+)\s*,\s*b\s*=\s*([0-9.]+)\s*\}'
$covers = [regex]::Matches($lua, "\btint\s*=\s*$rx")
$ring   = [regex]::Match($lua,  "\bring_tint\s*=\s*$rx")

# Historical baselines, in file order (small copper, medium wood, big iron).
$baseline = @(
    @{ Sum = 1.57; Name = 'copper'; Warm = $true  },  # 0.80+0.52+0.25
    @{ Sum = 1.42; Name = 'wood';   Warm = $true  },  # 0.66+0.45+0.31
    @{ Sum = 1.47; Name = 'iron';   Warm = $false }   # 0.42+0.47+0.58
)

$failures = @()

if (-not $ring.Success) {
    $failures += 'ring_tint missing from manhole-shared.lua'
} else {
    $r = [double]$ring.Groups[1].Value; $g = [double]$ring.Groups[2].Value; $b = [double]$ring.Groups[3].Value
    if (-not ($r -gt 0.6 -and $g -gt 0.5 -and $b -lt 0.35 -and $r -gt $b -and $g -gt $b)) {
        $failures += "ring_tint not bright yellow (r=$r g=$g b=$b)"
    }
}

if ($covers.Count -ne 3) {
    $failures += "expected 3 plate tints, found $($covers.Count)"
} else {
    for ($i = 0; $i -lt 3; $i++) {
        $r = [double]$covers[$i].Groups[1].Value
        $g = [double]$covers[$i].Groups[2].Value
        $b = [double]$covers[$i].Groups[3].Value
        $bl = $baseline[$i]
        if (($r + $g + $b) -le $bl.Sum) {
            $failures += "$($bl.Name) tint not lightened (sum $([math]::Round($r+$g+$b,2)) <= baseline $($bl.Sum))"
        }
        if ($bl.Warm) {
            if (-not ($r -gt $g -and $g -gt $b)) { $failures += "$($bl.Name) tint lost warm hue (r=$r g=$g b=$b)" }
        } else {
            if (-not ($b -gt $r)) { $failures += "$($bl.Name) tint lost cool hue (r=$r g=$g b=$b)" }
        }
    }
}

if ($failures.Count) {
    Write-Host "CHECK FAILED:" -ForegroundColor Red
    $failures | ForEach-Object { Write-Host "  - $_" -ForegroundColor Red }
    exit 1
}
Write-Host "CHECK PASSED: ring_tint yellow; all plate tints lightened, hue preserved" -ForegroundColor Green
