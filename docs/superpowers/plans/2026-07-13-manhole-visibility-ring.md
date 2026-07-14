# Manhole Vault Visibility Ring Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Make all three manhole vault tiers easy to spot on any terrain by painting a bright yellow safety ring around each plate and modestly lightening the three plate tints.

**Architecture:** Keep the mod's "grayscale asset + runtime `tint`" philosophy. A new grayscale annulus sprite is added as the bottom layer of each vault's `pictures`, colorized yellow via a shared `ring_tint`; the existing tinted plate draws on top. Plate tints are lightened in the single source of truth, `manhole-shared.lua`. No runtime code.

**Tech Stack:** Factorio 2.0 data stage (Lua 5.2), PowerShell 7 (`pwsh`) + `System.Drawing` (GDI+) for the committed art generator.

## Global Constraints

- **Data stage only.** No `control.lua`, no events, no runtime scripting. The "zero UPS" guarantee must hold.
- **Grayscale + runtime tint.** All new art is grayscale on a transparent background; color comes from `tint` in Lua. No baked-in color.
- **Do not edit `data-final-fixes.lua`.** Stats/recipes/tech derivation is out of scope.
- **Exact new asset filenames** (referenced from Lua): `graphics/entity/manhole-ring.png` (96×96), `graphics/entity/manhole-ring-big.png` (192×192).
- **Remnant art unchanged.** The corpse `animation.layers` block in `data.lua` gets no ring.
- **`connection_points` stays a single entry.** Its count must equal the picture *variation* count, not the layer count; both layers are single non-rotating variations (`direction_count = 1`), so `data.lua:67` is left as-is.
- **`.ps1` tooling is `export-ignore`d** from the shipped zip by `.gitattributes`; PNGs are re-included. Do not add `.ps1` to the re-include list.
- **Conventional Commits.** Art/config changes use `graphics:` (patch release). Do **not** hand-edit `info.json` `version` or `changelog.txt` — the release bot owns them. Work stays on branch `feat/manhole-vaults`.
- **Exact tint values** (decided; copied verbatim into Lua and the color gate):
  - `ring_tint` (yellow): `{ r = 0.95, g = 0.80, b = 0.15 }`
  - copper (small): `{ r = 0.80, g = 0.52, b = 0.25 }` → `{ r = 0.90, g = 0.62, b = 0.34 }`
  - wood (medium): `{ r = 0.66, g = 0.45, b = 0.31 }` → `{ r = 0.76, g = 0.55, b = 0.40 }`
  - iron (big): `{ r = 0.42, g = 0.47, b = 0.58 }` → `{ r = 0.54, g = 0.59, b = 0.70 }`

## File Structure

- `tools/generate-ring.ps1` — **create.** Draws the two grayscale annulus PNGs. Single source of the ring art.
- `tools/check-ring.ps1` — **create.** Asserts ring-PNG output invariants (size, format, transparent hole/corner, bright grayscale band). Task 1's gate.
- `tools/check-tints.ps1` — **create.** Parses `manhole-shared.lua` and asserts the four tint values satisfy their requirements (ring reads yellow; each plate tint brighter than its old baseline with hue preserved). Task 2's gate.
- `tools/check-ring-layer.ps1` — **create.** Asserts `data.lua` adds the ring as the bottom `pictures` layer. Task 3's gate.
- `graphics/entity/manhole-ring.png`, `graphics/entity/manhole-ring-big.png` — **create** (generator output, committed).
- `manhole-shared.lua` — **modify.** Add `ring_tint`; add per-tier `ring`/`ring_size`; lighten the three `tint` values.
- `data.lua` — **modify.** Add the ring layer to `entity.pictures.layers`.

---

### Task 1: Yellow safety ring sprites + generator + gate

Create the committed generator that draws two grayscale annulus PNGs and the checker that guards their invariants. The ring canvas is 1.5× its plate's canvas (96 vs 64, 192 vs 128) so the band, when centered on the entity, encircles the plate and extends past its edge. Deliverable: two ring PNGs that pass the checker.

**Files:**
- Create: `tools/check-ring.ps1`
- Create: `tools/generate-ring.ps1`
- Create (generator output): `graphics/entity/manhole-ring.png`, `graphics/entity/manhole-ring-big.png`

**Interfaces:**
- Consumes: nothing (first task).
- Produces:
  - `graphics/entity/manhole-ring.png` (96×96) and `graphics/entity/manhole-ring-big.png` (192×192): 32bpp ARGB grayscale annulus, transparent centre hole + corners. Consumed by `manhole-shared.lua` (Task 2, as `ring`) and `data.lua` (Task 3).
  - Ring geometry constants (generator-internal): `$BandGray = 230`, `$InnerFrac = 0.313`, `$OuterFrac = 0.480` (fractions of canvas size).

- [ ] **Step 1: Write the gate `tools/check-ring.ps1`**

```powershell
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
```

- [ ] **Step 2: Run the gate to verify it fails (no PNGs yet)**

Run: `pwsh -NoProfile -File tools/check-ring.ps1`
Expected: FAIL — `graphics/entity/manhole-ring.png: missing` and `manhole-ring-big.png: missing`.

- [ ] **Step 3: Write the generator `tools/generate-ring.ps1`**

```powershell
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
```

- [ ] **Step 4: Generate, then run the gate — both pass**

Run: `pwsh -NoProfile -File tools/generate-ring.ps1 && pwsh -NoProfile -File tools/check-ring.ps1`
Expected: two `wrote ...` lines then `done.`, followed by `CHECK PASSED: both ring PNGs OK`.

- [ ] **Step 5: Eyeball the two PNGs**

Open `graphics/entity/manhole-ring.png` and `manhole-ring-big.png`. Confirm each is a clean grayscale ring (bright band, transparent hole in the middle, transparent outside), smoothly antialiased.

- [ ] **Step 6: Commit**

```bash
git add tools/generate-ring.ps1 tools/check-ring.ps1 \
        graphics/entity/manhole-ring.png graphics/entity/manhole-ring-big.png
git commit -m "graphics: add yellow safety ring sprites and generator"
```

---

### Task 2: Lighten plate tints + add the shared yellow ring tint

Update the single source of truth, `manhole-shared.lua`: lighten the three plate `tint` values (hue preserved, brighter), add the shared `ring_tint`, and add per-tier `ring`/`ring_size` fields so `data.lua` can reference the sprites. A parsing gate asserts the colors are correct. Deliverable: `manhole-shared.lua` carries the new values and passes the color gate.

**Files:**
- Create: `tools/check-tints.ps1`
- Modify: `manhole-shared.lua` (the three tier `tint` lines; add `shared.ring_tint`; add `ring`/`ring_size` per tier)

**Interfaces:**
- Consumes: the ring PNG filenames from Task 1 (`manhole-ring.png`, `manhole-ring-big.png`).
- Produces (read by `data.lua` in Task 3):
  - `shared.ring_tint = { r = 0.95, g = 0.80, b = 0.15 }`
  - each tier gains `ring = <filename>` and `ring_size = <int>`: small/medium → `"manhole-ring.png"`/`96`; big → `"manhole-ring-big.png"`/`192`.
  - lightened per-tier `tint` values (see Global Constraints).

- [ ] **Step 1: Write the color gate `tools/check-tints.ps1`**

```powershell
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
```

- [ ] **Step 2: Run the gate against the current (old) Lua to verify it fails**

Run: `pwsh -NoProfile -File tools/check-tints.ps1`
Expected: FAIL — `ring_tint missing from manhole-shared.lua` and three `... tint not lightened (sum <= baseline)` lines (the plate tints still equal their baselines).

- [ ] **Step 3: Add `shared.ring_tint` to `manhole-shared.lua`**

In `manhole-shared.lua`, immediately after the `shared.wood_replacement = "stone-brick"` line (currently line 54), add:

```lua

-- Fixed yellow "safety band" applied to the ring sprite layer on every tier, so a
-- placed vault is easy to spot on any terrain. The ring is a grayscale annulus
-- (graphics/entity/manhole-ring*.png); this tint colorizes it at runtime, exactly
-- as each tier's `tint` colorizes the grayscale plate. See data.lua.
shared.ring_tint = { r = 0.95, g = 0.80, b = 0.15 }
```

- [ ] **Step 4: Lighten tints and add `ring`/`ring_size` on all three tiers**

In `manhole-shared.lua`, in the `shared.tiers` table, make the three edits below. For the **small** tier, replace:

```lua
        tint = { r = 0.80, g = 0.52, b = 0.25 }, -- copper
        cover = "manhole-cover.png",
        cover_size = 64,
```

with:

```lua
        tint = { r = 0.90, g = 0.62, b = 0.34 }, -- copper (lightened for visibility)
        cover = "manhole-cover.png",
        cover_size = 64,
        ring = "manhole-ring.png",
        ring_size = 96,
```

For the **medium** tier, replace:

```lua
        tint = { r = 0.66, g = 0.45, b = 0.31 }, -- warm wood, matches medium pole
        cover = "manhole-cover.png",
        cover_size = 64,
```

with:

```lua
        tint = { r = 0.76, g = 0.55, b = 0.40 }, -- warm wood (lightened for visibility)
        cover = "manhole-cover.png",
        cover_size = 64,
        ring = "manhole-ring.png",
        ring_size = 96,
```

For the **big** tier, replace:

```lua
        tint = { r = 0.42, g = 0.47, b = 0.58 }, -- iron
        cover = "manhole-cover-big.png",
        cover_size = 128,
```

with:

```lua
        tint = { r = 0.54, g = 0.59, b = 0.70 }, -- iron (lightened for visibility)
        cover = "manhole-cover-big.png",
        cover_size = 128,
        ring = "manhole-ring-big.png",
        ring_size = 192,
```

- [ ] **Step 5: Run the gate to verify it passes**

Run: `pwsh -NoProfile -File tools/check-tints.ps1`
Expected: `CHECK PASSED: ring_tint yellow; all plate tints lightened, hue preserved`.

- [ ] **Step 6: Commit**

```bash
git add tools/check-tints.ps1 manhole-shared.lua
git commit -m "graphics: lighten vault tints and add shared yellow ring tint"
```

---

### Task 3: Draw the ring layer under each vault cover

Add the ring as the bottom layer of `entity.pictures.layers` in `data.lua`, tinted with `shared.ring_tint`, so the plate draws on top and the yellow band encircles it. Deliverable: each live vault renders a yellow ring; remnant and `connection_points` unchanged; confirmed in-game.

**Files:**
- Create: `tools/check-ring-layer.ps1`
- Modify: `data.lua` (the `entity.pictures` assignment, currently lines 50-62)

**Interfaces:**
- Consumes: `cfg.ring`, `cfg.ring_size` (Task 2) and `shared.ring_tint` (Task 2); the ring PNGs (Task 1).
- Produces: no new Lua symbols; the runtime render of each vault gains a bottom ring layer.

- [ ] **Step 1: Write the layer gate `tools/check-ring-layer.ps1`**

```powershell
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
```

- [ ] **Step 2: Run the gate against the current `data.lua` to verify it fails**

Run: `pwsh -NoProfile -File tools/check-ring-layer.ps1`
Expected: FAIL — `data.lua does not reference cfg.ring` and `... shared.ring_tint`.

- [ ] **Step 3: Add the ring layer in `data.lua`**

In `data.lua`, replace the entire `entity.pictures` assignment (the block from `entity.pictures = {` through its closing `}` at lines 50-62):

```lua
    entity.pictures = {
        layers = {
            {
                filename = shared.mod .. "/graphics/entity/" .. cfg.cover,
                priority = "extra-high",
                width = cfg.cover_size,
                height = cfg.cover_size,
                scale = 0.5,
                tint = cfg.tint,
                direction_count = 1,
            },
        },
    }
```

with (ring first = bottom layer, plate drawn on top):

```lua
    entity.pictures = {
        layers = {
            -- Yellow "safety band" so the vault is easy to spot on any terrain.
            -- Grayscale annulus tinted at runtime; larger canvas than the plate so
            -- it encircles and extends past the cover. Bottom layer: plate on top.
            {
                filename = shared.mod .. "/graphics/entity/" .. cfg.ring,
                priority = "extra-high",
                width = cfg.ring_size,
                height = cfg.ring_size,
                scale = 0.5,
                tint = shared.ring_tint,
                direction_count = 1,
            },
            {
                filename = shared.mod .. "/graphics/entity/" .. cfg.cover,
                priority = "extra-high",
                width = cfg.cover_size,
                height = cfg.cover_size,
                scale = 0.5,
                tint = cfg.tint,
                direction_count = 1,
            },
        },
    }
```

Note: `entity.connection_points = { entity.connection_points[1] }` on the next line stays unchanged — adding layers does not add picture variations, so one connection point is still correct.

- [ ] **Step 4: Run the layer gate to verify it passes**

Run: `pwsh -NoProfile -File tools/check-ring-layer.ps1`
Expected: `CHECK PASSED: ring is the bottom cover layer; remnant untouched`.

- [ ] **Step 5: Re-run all three gates together (regression)**

Run: `pwsh -NoProfile -File tools/check-ring.ps1 && pwsh -NoProfile -File tools/check-tints.ps1 && pwsh -NoProfile -File tools/check-ring-layer.ps1`
Expected: three `CHECK PASSED` lines.

- [ ] **Step 6: Manual in-game verification (not scriptable from CI)**

Enable the mod (already in Factorio's `mods/`), start/reload a save, then per the `README.md` checklist:
1. Place a **small**, **medium**, and **big** vault. Each shows a bright **yellow ring** around a lightened plate.
2. Move them onto **grass**, **desert**, and **dirt** — confirm the ring makes each easy to spot on every terrain and the ring is centred on the plate (no offset).
3. Confirm the ring sits *under* the plate edge (plate on top, band extending outward).
4. **Mine** one vault — confirm the remnant corpse is unchanged (no ring, still cracked plate).
5. Open the crafting menu — the item icons are unaffected (icons don't use `pictures`).

If the yellow shade, ring thickness, or plate lightening needs tuning, adjust `shared.ring_tint`/`tint` in `manhole-shared.lua` (re-run `check-tints.ps1`) or `$InnerFrac`/`$OuterFrac`/`ring_size` in `generate-ring.ps1` + `manhole-shared.lua` (re-generate, re-run `check-ring.ps1`), then re-verify in-game.

- [ ] **Step 7: Commit**

```bash
git add tools/check-ring-layer.ps1 data.lua
git commit -m "graphics: draw a yellow safety ring under each manhole vault"
```

---

## Final Verification (after all tasks)

1. **All gates green:** `pwsh -NoProfile -File tools/generate-ring.ps1 && pwsh -NoProfile -File tools/check-ring.ps1 && pwsh -NoProfile -File tools/check-tints.ps1 && pwsh -NoProfile -File tools/check-ring-layer.ps1` → four success lines.
2. **Packaging:** `git archive --format zip --prefix buried-power-transmission/ --worktree-attributes --output /tmp/bpt-pkg-check.zip HEAD` then list it — the two new PNGs appear under `graphics/entity/`; no `tools/*.ps1` is present (they are `export-ignore`d).
3. **In-game:** the Task 3 Step 6 checklist passes on grass, desert, and dirt.

## Self-Review Notes

- **Spec coverage:** yellow ring sprite (T1), shared `ring_tint` + lightened tints in the single source of truth (T2), ring layer under the plate in `data.lua` (T3), remnant left untouched (T3 gate + constraint), runtime-impact/zero-UPS honored (data-stage only, no `control.lua`), in-game verification on grass/desert/dirt (T3 S6). All spec sections mapped.
- **Deviation from spec:** big ring canvas is **192** (spec said "~160"), chosen so both rings use the same 1.5× plate ratio and one geometry formula. Within the spec's stated tunables.
- **Type/name consistency:** `cfg.ring`, `cfg.ring_size`, `shared.ring_tint`, ring filenames `manhole-ring.png`/`manhole-ring-big.png`, and sizes 96/192 are identical across T1 (asset), T2 (config) and T3 (render). Gate scripts `check-ring.ps1`/`check-tints.ps1`/`check-ring-layer.ps1` referenced consistently.
- **No placeholders:** every step has full script/code and exact run commands with expected output.
```
