[![Release](https://github.com/derekbassett/buried-power-transmission/actions/workflows/release.yml/badge.svg?branch=main)](https://github.com/derekbassett/buried-power-transmission/actions/workflows/release.yml)

# Buried Power Transmission

Replaces long pole runs with **manhole vaults you can drive straight over**. Same
wire reach as vanilla poles, no supply area, no collision with vehicles or biters,
but still blocks building placement. Script-free, zero UPS impact. Never take out
an outpost's power with your tank again.

## What it does

Adds three "manhole vault" entities that twin the vanilla electric poles:

| Vault | Twins | Footprint | Wire reach |
| ----- | ----- | --------- | ---------- |
| Small manhole vault | Small electric pole | 1×1 | inherited from small pole |
| Medium manhole vault | Medium electric pole | 1×1 | inherited from medium pole |
| Big manhole vault | Big electric pole | 2×2 | inherited from big pole |

A vault carries power exactly as far as the pole it twins, but has **no supply
area** — it is transmission only. You still place a real pole or substation where
you actually need to power machines. There is intentionally no substation twin
(a substation's whole identity is its supply area).

### How the drive-over works

Vaults use a custom collision mask that includes the generic `object` layer (shared
by every building and belt) but omits the `player`, `car`, and `is_object` layers.
The result:

- **Cars, tanks, the player, and biters pass straight through** — and biters won't
  target a vault.
- **Buildings, belts, rails, and other poles cannot be placed on top** of a vault —
  it still occupies buildable ground.
- Vaults cannot be placed on water.

This is a pure data-stage entity definition. There is **no `control.lua`, no events,
no runtime scripting** — hence the zero-UPS guarantee.

### Wires are drawn, anchored to the cover

Both copper and circuit wires are drawn. Burying the *entity* is the point of the
mod; hiding the wires on top of that left power and circuit runs impossible to
trace or debug across a field of vaults, so the lines stay visible.

Because a vault is a flat plate rather than a pole, every wire is re-anchored onto
the manhole cover itself instead of the top of the mast belonging to the pole the
vault twins — otherwise the wires would float a few tiles up in mid-air. Red and
green spread to either side of centre; the spread widens for the 2x2 big vault.

### Stats, recipes and tech are derived, not hardcoded

Wire distance, health, and recipe ingredients are copied from the live pole
prototypes at load time, and each vault's recipe is inserted into whatever
technology unlocks the corresponding pole. This is done generically by scanning
prototypes, so the mod inherits rebalances from overhaul mods automatically —
including Pyanodon, where the pole techs are relocated (big pole behind niobium,
medium behind chromium) with no Pyanodon-specific code.

## Compatibility

- Requires `base >= 2.0`. Loads with or without Space Age.
- No hard dependency on Space Age, Quality, or any overhaul mod.

## Manual test checklist

Not yet automatically verifiable — confirm in-game before release:

1. Car and tank drive over all three vaults; player walks over them.
2. Biters path through and do not attack vaults unprovoked.
3. Assemblers, belts, rails, and other poles **cannot** be placed overlapping a vault.
4. Vaults cannot be placed on water; on Aquilo they can be placed directly on ice,
   the same as vanilla electric poles (Space Age).
5. Power flows manhole-to-manhole at exactly the source pole's wire reach; nothing
   receives supply directly from a vault.
6. Tech unlocks appear alongside the pole unlocks in vanilla **and** in a Pyanodon
   load (small manhole craftable at game start, where the small pole is).
7. Blueprint, deconstruct, undo, and upgrade-planner behave sanely; no crashes on
   load with Space Age on or off.

## Art

Ships with placeholder cover art for now; see [`ATTRIBUTION.md`](ATTRIBUTION.md) for
the planned CC0 final textures.

## Releasing

This repo auto-releases via [semantic-release](https://github.com/semantic-release/semantic-release)
on every push to `main`: the version and `changelog.txt` are derived from
[Conventional Commit](https://www.conventionalcommits.org/) messages and published
to the [Factorio Mod Portal](https://mods.factorio.com). Do not hand-edit the
`version` field in `info.json` or `changelog.txt`. Work on a branch and merge to
`main` to cut a release. Commit-type → changelog-section mapping lives in
[`.releaserc`](.releaserc).
