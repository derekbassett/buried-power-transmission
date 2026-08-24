#requires -Version 7
# Structure gate: asserts data.lua adds the ring as the BOTTOM pictures layer
# (ring layer references cfg.ring + shared.ring_tint and appears before cfg.cover),
# and that the remnant animation still does NOT reference the ring.
Set-StrictMode -Version Latest
$root = Split-Path -Parent $PSScriptRoot
$data = Get-Content (Join-Path $root 'data.lua') -Raw

$failures = @()

$iRing  = $data.IndexOf('cfg.ring')
$iTint  = $data.IndexOf('shared.ring_tint')
$iCover = $data.IndexOf('cfg.cover')

if ($iRing  -lt 0) { $failures += 'data.lua does not reference cfg.ring' }
if ($iTint  -lt 0) { $failures += 'data.lua does not reference shared.ring_tint' }
if ($iCover -lt 0) { $failures += 'data.lua no longer references cfg.cover' }
if ($iRing -ge 0 -and $iCover -ge 0 -and $iRing -gt $iCover) {
    $failures += 'ring layer must come before (under) the cover layer'
}

# The remnant reuses cfg.remnant, not cfg.ring; make sure we did not add a ring there.
$animIdx = $data.IndexOf('animation')
if ($animIdx -ge 0) {
    $tail = $data.Substring($animIdx)
    if ($tail.Contains('cfg.ring') -or $tail.Contains('shared.ring_tint')) {
        $failures += 'remnant animation should not reference the ring'
    }
}

if ($failures.Count) {
    Write-Host "CHECK FAILED:" -ForegroundColor Red
    $failures | ForEach-Object { Write-Host "  - $_" -ForegroundColor Red }
    exit 1
}
Write-Host "CHECK PASSED: ring is the bottom cover layer; remnant untouched" -ForegroundColor Green
