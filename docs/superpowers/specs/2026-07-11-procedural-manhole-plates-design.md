# Procedural Manhole Plate Art — Design

## Goal

Replace the placeholder manhole-cover sprites with final art in the style of a
rectangular riveted industrial hatch (inspired by, but not copied from, the
pipemod `underground-cap` look). The art is generated procedurally so it stays
crisp at game size, needs no external assets, and carries no third-party
licensing obligations.

## Why procedural (not a CC0 photo)

The covers render small: `scale = 0.5` in `data.lua`, so the 64px small/medium
cover is ~32px on screen and the 128px big cover ~64px. A downscaled photo turns
to mush at that size and carries baked-in lighting/perspective that will not sit
flat top-down. Hand/procedurally authored sprites read cleanly at these sizes,
which is why Factorio art (and pipemod's caps) is authored rather than
photographic. Authoring our own geometry inspired by the pipemod *look* is clean:
the general appearance of a riveted hatch is not copyrightable, and no pipemod
pixels are used. The result stays pure MIT with no attribution obligations.

## Non-goals

- No changes to `data.lua`, `manhole-shared.lua`, or `data-final-fixes.lua`. The
  covers stay grayscale with transparent background so the existing per-tier
  `tint` (copper / wood / iron) keeps colorizing them at runtime.
- No external textures, downloads, or CC0 grain (a later optional enhancement).
- No new runtime code — the mod stays data-stage only.

## Architecture

A single committed generator script, `tools/generate-graphics.ps1`, using
PowerShell `System.Drawing` (the same lane as the existing placeholder
generator — no new dependencies). Running it regenerates all five PNGs the mod
already references by name and size. The script being committed makes the art
reproducible and reviewable in the diff.

### Outputs (exact names and sizes the mod already expects)

| File | Size | Purpose |
|---|---|---|
| `graphics/entity/manhole-cover.png` | 64x64 | small + medium cover |
| `graphics/entity/manhole-cover-big.png` | 128x128 | big cover |
| `graphics/entity/manhole-remnant.png` | 64x64 | small/medium remnant |
| `graphics/entity/manhole-remnant-big.png` | 128x128 | big remnant |
| `graphics/icons/manhole.png` | 64x64 | shared icon |

## Components

One drawing function, `New-PlateBitmap -Size N -Variant <cover|remnant|icon>`,
returns a 32bpp ARGB bitmap drawn with antialiasing. Layers, in order:

1. **Silhouette** — a chamfered rectangle (rounded octagon) via `GraphicsPath`,
   filling the tile with a small transparent margin. Everything outside is
   transparent.
2. **Shadow** (cover and big variants only; skipped for the icon) — a soft dark
   rounded-rect offset down-right at low alpha, so the plate seats on the ground.
3. **Bevel rim** — a raised outer frame, lighter top-left grading to darker
   bottom-right, giving a top-down 3D read.
4. **Rivets** — a ring of small bolts inset from the rim, each with a top-left
   highlight and bottom-right shadow. Count scales with plate size.
5. **Recessed center panel** — a slightly darker inner octagon with a subtle
   seam / handle slot echoing the pipemod hatch.
6. **Remnant variant** — the same plate, darkened overall, with a few jagged
   crack lines overlaid and the rim partly broken.
7. **Icon variant** — the cover render without the ground shadow, centered.

## Calibration

Factorio's `tint` multiplies the sprite RGB, so the grayscale base must be drawn
light or tinted tiers look muddy. Target values (0-255):

- surface ~200
- rim highlight ~235
- rim / recess shadow ~150
- rivet highlight ~245
- rivet shadow ~130

All exposed as constants at the top of the script: rivet count, rim width,
chamfer size, bevel contrast, base gray, shadow offset, shadow alpha. During
implementation, preview a per-tier tinted render (multiply the grayscale output
by each tier's `tint` from `manhole-shared.lua`) to confirm copper/wood/iron read
correctly before loading the game.

## Docs touched

- `ATTRIBUTION.md` — replace the "planned CC0 photo" section with: covers are
  original authored art, no third-party rights, part of the MIT mod, no
  attribution required.
- `CLAUDE.md` (the graphics invariant, ~lines 48-49) — update the "final CC0 art
  tracked in ATTRIBUTION.md" note to reflect procedurally-authored final art.

## Verification

No Lua or gameplay change, so:

1. Run `tools/generate-graphics.ps1`; confirm all five PNGs are written at the
   correct sizes with transparent backgrounds.
2. Visually inspect each PNG, plus a simulated per-tier tint preview.
3. Load in-game and walk the manual checklist in `README.md` (Factorio cannot be
   scripted from CI here).

## Risks / open questions

- Exact rivet count and chamfer proportions are aesthetic; tune during
  implementation against the tinted preview.
- If the flat procedural surface reads as too plain in-game, the agreed fallback
  is to add a desaturated CC0 metal grain fill (a separate, later enhancement
  with its own attribution line) — out of scope for this spec.
