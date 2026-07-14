#requires -Version 7
# Grayscale yellow-ring (annulus) generator for buried-power-transmission.
# Draws a bright grayscale ring on a transparent background so the mod's
# `ring_tint` colorizes it yellow at runtime. Canvas is 1.5x the plate canvas so
# the centred ring encircles the plate and extends past its edge.
# Run:  pwsh -NoProfile -File tools/generate-ring.ps1
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing

$BandGray  = 230     # bright, so the yellow tint reads clean (tint multiplies RGB)
$InnerFrac = 0.313   # inner radius / size  (~ plate outer edge once centred)
$OuterFrac = 0.480   # outer radius / size  (~2% canvas margin)

function New-RingBitmap([int]$Size) {
    $bmp = New-Object System.Drawing.Bitmap($Size, $Size, `
        [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
    $gfx = [System.Drawing.Graphics]::FromImage($bmp)
    try {
        $gfx.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
        $gfx.Clear([System.Drawing.Color]::Transparent)

        $cx    = $Size / 2.0
        $outer = $Size * $OuterFrac
        $inner = $Size * $InnerFrac

        # Fill the outer disc bright, then punch the inner disc back to transparent.
        $band = New-Object System.Drawing.SolidBrush (
                  [System.Drawing.Color]::FromArgb(255, $BandGray, $BandGray, $BandGray))
        $gfx.FillEllipse($band, [single]($cx - $outer), [single]($cx - $outer),
                                [single](2 * $outer), [single](2 * $outer))
        $band.Dispose()

        $prev = $gfx.CompositingMode
        $gfx.CompositingMode = [System.Drawing.Drawing2D.CompositingMode]::SourceCopy
        $hole = New-Object System.Drawing.SolidBrush ([System.Drawing.Color]::Transparent)
        $gfx.FillEllipse($hole, [single]($cx - $inner), [single]($cx - $inner),
                                [single](2 * $inner), [single](2 * $inner))
        $hole.Dispose()
        $gfx.CompositingMode = $prev
    } finally { $gfx.Dispose() }
    $bmp
}

$root = Split-Path -Parent $PSScriptRoot
$outputs = @(
    @{ Path = 'graphics/entity/manhole-ring.png';     Size = 96  },
    @{ Path = 'graphics/entity/manhole-ring-big.png'; Size = 192 }
)
foreach ($o in $outputs) {
    $full = Join-Path $root $o.Path
    $dir  = Split-Path -Parent $full
    if (-not (Test-Path $dir)) { New-Item -ItemType Directory -Force $dir | Out-Null }
    $bmp = New-RingBitmap $o.Size
    $bmp.Save($full, [System.Drawing.Imaging.ImageFormat]::Png)
    $bmp.Dispose()
    Write-Host "wrote $($o.Path) ($($o.Size)x$($o.Size))"
}
Write-Host "done."
