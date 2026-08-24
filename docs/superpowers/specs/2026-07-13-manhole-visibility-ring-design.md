# Manhole Vault Visibility Ring — Design Spec

**Date:** 2026-07-13
**Status:** Approved (brainstorming), pending implementation plan
**Branch:** `feat/manhole-vaults`

## Problem

The small-tier manhole vault is tinted copper (`{0.80, 0.52, 0.25}`). Against warm
terrain (desert, dirt) the plate blends into the ground and is hard to spot. The
medium (wood) and big (iron) tiers share the same low-contrast risk to a lesser
degree. We want placed vaults to be easy to locate on any terrain.

## Goal

Make all three vault tiers visually pop against any terrain, via two combined
changes:

1. A **bright yellow safety ring** painted around each plate (the primary
   visibility win — high contrast on grass, desert, and dirt alike).
2. A **modest lightening** of the three plate tints (a gentle secondary boost;
   each hue preserved, just brighter).

Applies to all three tiers (small, medium, big). Live vault covers only — the
remnant corpse is unchanged.

## Non-goals

- No change to the remnant/corpse art (it despawns in 15 minutes; you don't need
  to spot it on the map).
- No runtime scripting. The mod stays data-stage only; the "zero UPS" guarantee is
  preserved (see Runtime Impact).
- No change to collision, wire reach, supply area, recipes, or tech.

## Approach

Keep the mod's established "**grayscale asset + runtime `tint`**" philosophy. The
ring is authored as a grayscale annulus sprite and colorized yellow at runtime via
a fixed tint, exactly as the plate is colorized per tier. This keeps the yellow
adjustable from Lua and reuses one asset across all tiers.

### 1. New ring sprites (grayscale, transparent background)

Two new committed assets:

- `graphics/entity/manhole-ring.png` — for small + medium (matches the shared
  64px cover's usage).
- `graphics/entity/manhole-ring-big.png` — for big (matches the 128px big cover).

Each is a **bright grayscale annulus** (ring band) on a transparent background.
The ring **canvas is larger than the plate** so the band encircles the plate and
extends past its outer edge, reading as a painted circle on the ground rather than
a thin rim highlight:

- `manhole-ring.png`: ~96×96 (vs the 64×64 cover).
- `manhole-ring-big.png`: ~160×160 (vs the 128×128 big cover).

Because the sprite is centered on the entity (`shift = {0,0}`), the larger canvas
extends the ring symmetrically beyond the plate. The band's **inner radius ≈ the
plate's outer radius** so it hugs the plate and extends outward. Drawn near the
top-value grayscale (~230) so the yellow tint reads bright and clean (tint
multiplies sprite RGB — a dark ring would go muddy).

Produced by a small committed generator, `tools/generate-ring.ps1` (PowerShell
`System.Drawing`, same technique as the existing placeholder art), so the art is
reproducible and reviewable in-diff. `.ps1` files are already `export-ignore`d
from the shipped zip by `.gitattributes`; the PNGs are re-included.

### 2. Config changes (`manhole-shared.lua`)

- Add a shared constant `shared.ring_tint` — the fixed yellow applied to every
  tier's ring (a single safety color means the same thing across tiers).
  Proposed starting value: `{ r = 0.95, g = 0.80, b = 0.15 }` (bright
  amber-yellow), to be tuned in-game.
- Add per-tier `ring` (filename) and `ring_size` fields, mirroring the existing
  `cover`/`cover_size` pattern:
  - small, medium → `ring = "manhole-ring.png"`, `ring_size = 96`.
  - big → `ring = "manhole-ring-big.png"`, `ring_size = 160`.
- Lighten the three `tint` values modestly, each hue preserved. Proposed starting
  values (to be tuned in-game):
  - copper `{0.80, 0.52, 0.25}` → `{0.90, 0.62, 0.34}`
  - wood   `{0.66, 0.45, 0.31}` → `{0.76, 0.55, 0.40}`
  - iron   `{0.42, 0.47, 0.58}` → `{0.54, 0.59, 0.70}`

### 3. Render changes (`data.lua`)

In the `entity.pictures.layers` table, add the ring as the **first (bottom)**
layer, before the existing cover layer, so the plate draws on top and the ring
peeks out around/beneath the plate edge (vault seated in a painted circle):

```lua
entity.pictures = {
    layers = {
        {   -- yellow safety ring (bottom layer)
            filename = shared.mod .. "/graphics/entity/" .. cfg.ring,
            priority = "extra-high",
            width = cfg.ring_size,
            height = cfg.ring_size,
            scale = 0.5,
            tint = shared.ring_tint,
            direction_count = 1,
        },
        {   -- existing tinted plate cover (drawn on top)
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

The `connection_points` count must still equal the picture **variation** count.
Both layers are single non-rotating variations (`direction_count = 1`), so the
existing single connection point is unchanged — adding layers does not add
variations.

The **remnant** `animation.layers` block is left untouched (no ring).

## Runtime Impact

- **Simulation (UPS):** zero change. No `control.lua`, no events; the vault
  updates identically. The headline "zero UPS" guarantee holds.
- **Rendering (FPS):** one extra static sprite quad per on-screen vault, batched
  with other statics; off-screen vaults cost nothing. Still lighter than a real
  pole, which draws wire layers we disabled.
- **VRAM:** two additional small grayscale sprites in the atlas. Trivial one-time
  load cost.

## Testing / Verification

Factorio can't be driven from CI here, so verification is the generator's own
checks plus manual in-game inspection:

1. **Generator runs** and writes the two ring PNGs at the expected sizes, 32bpp
   ARGB, transparent background, bright grayscale band. A small check asserts
   these invariants.
2. **Tint preview** (offline): multiply the grayscale ring by `ring_tint` and
   confirm it reads as bright yellow, and multiply each cover by its lightened
   tint to confirm hue is preserved and brightness increased.
3. **In-game (manual):** place small/medium/big vaults on grass, desert, and dirt;
   confirm the yellow ring makes each easy to spot and the lightened plate reads
   cleanly at game scale. Mine one to confirm the remnant is unchanged. Check the
   crafting-menu icon is unaffected (icons don't use `pictures`).

## Tunables (settle in-game)

- Exact `ring_tint` yellow shade.
- Ring band thickness and outer diameter (`ring_size` + the generator's band
  radii).
- How much to lighten each plate tint.

## Files Touched

- `manhole-shared.lua` — add `ring_tint`, per-tier `ring`/`ring_size`; lighten the
  three `tint` values.
- `data.lua` — add the ring layer to `entity.pictures.layers`.
- `graphics/entity/manhole-ring.png`, `graphics/entity/manhole-ring-big.png` — new
  committed assets.
- `tools/generate-ring.ps1` (+ optional check) — new committed generator.
- Docs: this spec.

## Commit / Release Notes

Conventional Commits required. The art + config land as `graphics:` (patch). Do
not hand-edit `info.json` version or `changelog.txt` — the release bot owns them.
Work stays on `feat/manhole-vaults`; merging to `main` triggers a release.
