# TASK.md — working notes

Personal scratch list for refining Buried Power Transmission. Check items off as
you address them. Tracked in git, but kept out of the released mod zip via
`export-ignore` in `.gitattributes`.

## Open issues

<!-- Add issues as you find them. Format:
- [ ] Short description — notes / where / repro
-->

_(none)_

## Observations / notes

- Poles only work within the transmission zone — a regular pole/substation must sit
  within a vault's wire reach to pick up power from the buried network. (Recording as
  observed behavior; this is the wire-distance limit, but worth documenting for users.)

## In-game verification checklist (from README)

_(all complete — see Done)_

## Polish / follow-ups

- [ ] Replace placeholder cover art with final CC0 textures (see ATTRIBUTION.md)
- [ ] Map/alt-mode legibility for buried runs (wires are hidden by design)
- [ ] Wish: show connection wires when a vault links to a real pole, but hide them
      vault-to-vault. Assumption: not possible — `draw_copper_wires` is a per-entity
      boolean (all lines or none), with no per-connection control at the data stage.
      TODO verify how the wire renders when a `draw=false` vault connects to a
      `draw=true` pole (does the pole's side still draw the line?).

- [ ] Dashed connection line instead of a copper wire. Findings (verified against API):
      - Data stage / script-free: NOT possible. The copper wire uses a single global
        sprite; `WireConnectionPoint` only has position offsets (no per-entity/
        per-connection sprite override), and `draw_copper_wires` is boolean.
        Replacing the global wire sprite would make ALL poles in the game dashed.
      - With control.lua: possible. `rendering.draw_line` supports dashes
        (`dash_length` / `gap_length`) and entity-anchored endpoints
        (`ScriptRenderTarget`). Cost: reintroduces runtime scripting (track
        connections + manage line objects on build/mine/rotate/blueprint/death/
        wire connect-disconnect, plus save-load + multiplayer), which breaks the
        "script-free" headline. Per-tick UPS is still ~zero (objects created only
        on connection change).
      - Idea to explore: only draw the dashed lines while the user HOVERS a vault
        (selected/highlighted), so the runtime cost is trivial and bounded. Review
        how the Pipe Visualizer and Belt Visualizer mods do their hover-triggered
        overlays for a pattern to copy.

      Design sketch (after reviewing PipeVisualizer-Updated + raiguard's
      pipe-visualization-overlay):
      - PipeVisualizer-Updated is the right TEMPLATE, but only for its scaffolding,
        not its engine. Borrow:
          * Trigger: `on_selected_entity_changed` gated behind a toggle shortcut
            (see its scripts/mouseover.lua) — draw on hover, clear when selection
            leaves. No on_tick polling for the trigger.
          * Per-player render targeting: pass `players = { player_index }` on every
            draw so only the hovering player sees it.
          * Anchor line endpoints to the entities themselves (auto-follow, no
            position recompute); `rendering.clear(script.mod_name)` for teardown.
          * Optional v2: a `from_hover` flag to distinguish transient hover vs a
            pinned visualization (second shortcut to pin).
      - DO NOT copy PipeVisualizer's heavy machinery: the BFS flood-fill iterator,
        `entities_per_tick` tick-throttling, and render-object pool. Those exist
        because fluid segments have no cheap adjacency. Electric poles give
        adjacency for free, so we draw a vault's connections synchronously on hover
        in O(neighbours) — a few lines, no queue, no tick-spreading.
      - raiguard's overlay mod doesn't transfer directly: it draws NO lines itself,
        it leans on the engine-native fluid-in-cursor visualization and only adds a
        dimming backdrop. There's no native "show placed poles' copper wires on
        hover", so we must draw lines ourselves. One transferable idea: optional
        `only_in_alt_mode` gating + subtle dim backdrop for contrast.
      - Minimal shape:
          on_selected_entity_changed (if enabled) and selected is a vault:
              destroy this player's previous line render objects
              for each copper connection of the vault:
                  rendering.draw_line{ from=vault, to=neighbour,
                    dash_length=0.25, gap_length=0.2, width=2,
                    color=..., players={player_index} }
          on selection change away / toggle off: destroy this player's objects
        No on_tick, no flood-fill; per-tick UPS stays ~zero (work only on
        selection-change events).
      - API detail to confirm first: 2.0 way to enumerate a pole's copper neighbours
        is `entity.get_wire_connector(defines.wire_connector_id.pole_copper)` ->
        `.connections`, each `.target.owner` is the connected pole. Legacy
        `entity.neighbours` may still work for copper — pick one when implementing.

## Done

- [x] Medium vault tint — applied `{ r = 0.66, g = 0.45, b = 0.31 }` (warm wood) in
      `manhole-shared.lua`, matching medium pole (`medium-electric-pole.png`, sampled
      avg wood R=138 G=95 B=66).
- [x] Re-checked small/big vault tints against their poles (small = copper, big = iron).
- [x] Vault ordering — vaults now grouped after the poles, small→big, in inventory and
      crafting menu. Items given explicit `order` under `a[energy]-cc[bpt-manhole]-…`;
      recipes inherit order from their product item.

In-game verification (from README):

- [x] Car and tank drive over all three vaults; player walks over them
- [x] Biters path through and do not attack vaults unprovoked
- [x] Assemblers, belts, rails, and other poles cannot be placed overlapping a vault
- [x] Vaults cannot be placed on water
- [x] Power flows manhole-to-manhole at exactly the source pole's wire reach; nothing gets supply directly from a vault [see Observations]
- [x] Tech unlocks appear alongside pole unlocks in vanilla AND under Pyanodon (small manhole craftable at game start)
- [x] Blueprint, deconstruct, undo, and upgrade-planner behave sanely; no crashes with Space Age on/off
- [x] Aquilo placement — vaults place directly on ice like vanilla poles (removed `meltable` from the mask)
