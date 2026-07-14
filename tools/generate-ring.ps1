#requires -Version 7
# Grayscale yellow-ring (annulus) generator for buried-power-transmission.
# Draws a bright grayscale ring on a transparent background so the mod's
# `ring_tint` colorizes it yellow at runtime. Canvas is 1.5x the plate canvas so
# the centred ring encircles the plate and extends past its edge.
#
# Factorio's camera is angled, so a plate on the ground is drawn foreshortened
# (an ellipse wider than tall). Each ring's `Aspect` (ry/rx) matches the plate it
# rings: the small/medium cover measures h/w ~= 0.71; the big cover is round (1.0).
# Run:  pwsh -NoProfile -File tools/generate-ring.ps1
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing

$BandGray    = 230     # bright, so the yellow tint reads clean (tint multiplies RGB)
$InnerRxFrac = 0.313   # inner x-radius / size  (~ plate outer edge once centred)
$OuterRxFrac = 0.396   # outer x-radius / size  (band width = Outer - Inner ~= 0.083)

function New-RingBitmap([int]$Size, [double]$Aspect) {
    $bmp = New-Object System.Drawing.Bitmap($Size, $Size, `
        [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $gfx = [System.Drawing.Graphics]::FromImage($bmp)
    try {
        $gfx.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
        $gfx.Clear([System.Drawing.Color]::Transparent)

        $cx     = $Size / 2.0
        $outRx  = $Size * $OuterRxFrac
        $inRx   = $Size * $InnerRxFrac
        $outRy  = $outRx * $Aspect
        $inRy   = $inRx  * $Aspect

        # Fill the outer ellipse bright, then punch the inner ellipse to transparent.
        $band = New-Object System.Drawing.SolidBrush (
                  [System.Drawing.Color]::FromArgb(255, $BandGray, $BandGray, $BandGray))
        $gfx.FillEllipse($band, [single]($cx - $outRx), [single]($cx - $outRy),
                                [single](2 * $outRx), [single](2 * $outRy))
        $band.Dispose()

        $prev = $gfx.CompositingMode
        $gfx.CompositingMode = [System.Drawing.Drawing2D.CompositingMode]::SourceCopy
        $hole = New-Object System.Drawing.SolidBrush ([System.Drawing.Color]::Transparent)
        $gfx.FillEllipse($hole, [single]($cx - $inRx), [single]($cx - $inRy),
                                [single](2 * $inRx), [single](2 * $inRy))
        $hole.Dispose()
        $gfx.CompositingMode = $prev
    } finally { $gfx.Dispose() }
    $bmp
}

$root = Split-Path -Parent $PSScriptRoot
$outputs = @(
    @{ Path = 'graphics/entity/manhole-ring.png';     Size = 96;  Aspect = 0.71 },
    @{ Path = 'graphics/entity/manhole-ring-big.png'; Size = 192; Aspect = 1.00 }
)
foreach ($o in $outputs) {
    $full = Join-Path $root $o.Path
    $dir  = Split-Path -Parent $full
    if (-not (Test-Path $dir)) { New-Item -ItemType Directory -Force $dir | Out-Null }
    $bmp = New-RingBitmap $o.Size $o.Aspect
    $bmp.Save($full, [System.Drawing.Imaging.ImageFormat]::Png)
    $bmp.Dispose()
    Write-Host "wrote $($o.Path) ($($o.Size)x$($o.Size), aspect $($o.Aspect))"
}
Write-Host "done."
