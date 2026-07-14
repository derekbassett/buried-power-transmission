#requires -Version 7
# Output-invariant gate for the yellow-ring sprites. Exits non-zero on any failure.
# Checks each ring PNG for: correct size, 32bpp ARGB, transparent corner, transparent
# centre (the hole), and an opaque bright-grayscale pixel on the band.
Set-StrictMode -Version Latest
Add-Type -AssemblyName System.Drawing

$root = Split-Path -Parent $PSScriptRoot
$expected = @(
    @{ Path = 'graphics/entity/manhole-ring.png';     Size = 96  },
    @{ Path = 'graphics/entity/manhole-ring-big.png'; Size = 192 }
)

$failures = @()
foreach ($e in $expected) {
    $full = Join-Path $root $e.Path
    if (-not (Test-Path $full)) { $failures += "$($e.Path): missing"; continue }

    $bmp = [System.Drawing.Bitmap]::new($full)
    try {
        if ($bmp.Width -ne $e.Size -or $bmp.Height -ne $e.Size) {
            $failures += "$($e.Path): size $($bmp.Width)x$($bmp.Height), expected $($e.Size)"
        }
        if ($bmp.PixelFormat -ne [System.Drawing.Imaging.PixelFormat]::Format32bppArgb) {
            $failures += "$($e.Path): pixel format $($bmp.PixelFormat), expected Format32bppArgb"
        }
        if ($bmp.GetPixel(0, 0).A -ne 0) { $failures += "$($e.Path): corner not transparent" }

        $c = [int]($e.Size / 2)
        if ($bmp.GetPixel($c, $c).A -ne 0) { $failures += "$($e.Path): centre hole not transparent" }

        # Sample the band at 40% of size along +x from centre (between inner 0.313 and outer 0.48).
        $bx = [int]($c + $e.Size * 0.40)
        $band = $bmp.GetPixel($bx, $c)
        if ($band.A -ne 255) { $failures += "$($e.Path): band not opaque at x=$bx (A=$($band.A))" }
        if ([math]::Abs($band.R - $band.G) -gt 8 -or [math]::Abs($band.G - $band.B) -gt 8) {
            $failures += "$($e.Path): band not grayscale (R=$($band.R) G=$($band.G) B=$($band.B))"
        }
        if ($band.R -lt 200) { $failures += "$($e.Path): band too dark (R=$($band.R), need >=200)" }
    } finally { $bmp.Dispose() }
}

if ($failures.Count) {
    Write-Host "CHECK FAILED:" -ForegroundColor Red
    $failures | ForEach-Object { Write-Host "  - $_" -ForegroundColor Red }
    exit 1
}
Write-Host "CHECK PASSED: both ring PNGs OK" -ForegroundColor Green
