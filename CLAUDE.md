# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## What this mod is

`buried-power-transmission` is a Factorio 2.0 mod. The concept (see `info.json`): replace long
power-pole runs with "manhole vault" entities you can drive over — same wire reach as vanilla poles,
but no supply area, no collision with vehicles or biters, while still blocking building placement.
Design goal stated in the description: **script-free, zero UPS impact** (i.e. define entities in the
data stage, avoid runtime `control.lua` logic where possible).

## Architecture

The whole mod is **data stage only — there is deliberately no `control.lua`, no events, no runtime
scripting.** That is the headline "zero UPS" guarantee; if a change seems to need runtime scripting,
stop and flag it rather than adding a control stage.

- `manhole-shared.lua` — a module `require`d by both data stages. Holds the single source of truth:
  the tier list (small/medium/big, each naming the vanilla pole it twins), per-tier tint/sprite/box
  config, the `bpt-manhole-<key>` naming helper, and the `walkable_mask`. Edit tiers here, not in the
  stage files.
- `data.lua` — for each tier, **deep-copies the live vanilla pole prototype** and overrides it into a
  vault: `supply_area_distance = 0`, the walkable `collision_mask`, wires re-anchored onto the flat cover, a flat
  manhole-cover sprite, plus a twin item and a remnant corpse. Deep-copying (not hardcoding) means
  `maximum_wire_distance`, `max_health`, and `connection_points` are inherited from base.
- `data-final-fixes.lua` — runs after all other mods so it sees final balance. Re-syncs
  `maximum_wire_distance`/`max_health` from the (possibly overhaul-rebalanced) live pole, derives each
  recipe by deep-copying the pole's recipe, and **inserts vault unlocks by scanning every technology**
  for `unlock-recipe` effects targeting a vanilla pole — never by naming techs. This is what makes it
  work unmodified under overhauls like Pyanodon.

### The collision mechanic (core design — do not "fix" it)

`walkable_mask` in `manhole-shared.lua` includes the generic `object` layer (shared by all buildings
and belts, so they can't build over a vault) but **omits `player`, `car`, and `is_object`** (so cars,
tanks, the player, and biters pass through and biters won't target it). Verified against vanilla
`core/lualib/collision-mask-defaults.lua`. Do not add `is_object`/`player`/`car` — that breaks
drive-over. `rail` is intentionally included to block laying track over a vault. No custom collision
layer is used.

### Invariants

- `supply_area_distance` is **0** on all three vaults. They are transmission only — never add supply
  area. There is no substation twin.
- Entity/item/recipe names are `bpt-manhole-{small,medium,big}` and this prefix is final (the portal
  name and prototype names can't change after first release).
- Graphics in `graphics/` are placeholders generated via PowerShell `System.Drawing` (grayscale covers
  tinted per tier); final CC0 art is tracked in `ATTRIBUTION.md`.
- The manual test checklist lives in `README.md`; the mod cannot be fully verified without loading it
  in-game (Factorio isn't scriptable from CI here).

## Factorio mod structure (when adding code)

- Entry points Factorio loads by filename convention at the mod root: `settings.lua` (settings stage),
  `data.lua` / `data-updates.lua` / `data-final-fixes.lua` (data stage, define prototypes), and
  `control.lua` (runtime — avoid per the zero-UPS goal). Reference:
  https://lua-api.factorio.com/latest/auxiliary/mod-structure.html
- Locale keys live in `locale/<lang>/*.cfg`. Entity/item names resolve to `[entity-name]` /
  `[item-name]` etc. sections keyed by prototype name.
- The `.vscode/settings.json` configures the Lua language server: runtime is **Lua 5.2**, and the
  Factorio globals (`data`, `game`, `script`, `storage`, `prototypes`, `settings`, `defines`, ...) are
  pre-declared. `lowercase-global` diagnostics are disabled. Keep new files compatible with this.

## Releasing (this is automated — do not hand-edit versions or changelog)

Releases run via **semantic-release** in `.github/workflows/release.yml`, triggered on every push to
`main`. It derives the next version and changelog entry from commit messages, publishes to the
Factorio Mod Portal (`semantic-release-factorio`, needs the `FACTORIO_TOKEN` secret), creates a GitHub
release, and commits the updated `changelog.txt` + `info.json` back.

- **The `version` field in `info.json` and `changelog.txt` are managed by the release bot.** Do not
  bump them manually.
- Because pushing to `main` releases, do feature work on a branch and merge when ready.
- Commit messages **must** follow Conventional Commits. Types and their changelog sections are defined
  in `.releaserc`. Relevant types: `feat`/`feature` → minor; a `BREAKING CHANGE` → major; and
  `fix`, `gui`, `balance`, `perf`, `compat`, `graphics`, `sound`, `locale`, `translate`, `control`,
  `info`, `other` → patch. Using an unlisted type will not trigger a release.

## Packaging

The release plugin packages the mod with `git archive`, so **`.gitattributes` decides what ends up in
the shipped zip** via `export-ignore`. Dotfolders and tooling are excluded; source, locale, docs, and
binary asset types (`.png`, `.ogg`, etc.) are explicitly re-included. When adding new asset types or
folders, verify they are not accidentally `export-ignore`d.

Test packaging locally:

```sh
git archive --format zip --prefix buried-power-transmission/ --worktree-attributes \
  --output buried-power-transmission_0.0.0.zip HEAD
```

To test the mod in-game, this repo already lives in Factorio's `mods/` directory, so Factorio loads it
directly — enable it in the mod list and start/reload a save.
