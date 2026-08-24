-- Shared configuration for buried-power-transmission, required by both
-- data.lua (entities/items/corpses) and data-final-fixes.lua (stats/recipes/tech).
-- Keeping the tier list in one place means the two data stages never drift apart.

local shared = {}

shared.mod = "__buried-power-transmission__"

-- Build the internal prototype name for a tier. This prefix is final and must
-- never change (the mod portal name derives from info.json, entity names from here).
function shared.name(key)
    return "bpt-manhole-" .. key
end

-- The core mechanic: a "walkable" collision mask verified against vanilla
-- core/lualib/collision-mask-defaults.lua.
--
-- Entities collide only when they share a layer. Reference vanilla masks:
--   building()  = {item, meltable, object, player, water_tile, is_object, is_lower_object}
--   car         = {player, car, train, is_object}
--   character   = {player, train, is_object}
--   unit(biter) = {player, train, is_object}
--
-- We include plain `object` (shared by every building/belt) so buildings can't be
-- placed on top, but we deliberately OMIT `player`, `car`, and `is_object` so that
-- cars, tanks, the player, and biters pass straight through and biters won't target
-- the vault. `water_tile` blocks placement on water.
--
-- We intentionally match vanilla electric poles by NOT including `meltable`: poles
-- can be placed directly on Aquilo ice, and vaults twin the poles, so they should
-- too. (Adding `meltable` would make vaults follow building rules and require
-- foundation on ice, unlike the poles they replace.)
--
-- Do NOT add `is_object`, `player`, or `car` here -- that breaks drive-over.
-- `rail` is a deliberate design decision: it blocks laying track over a vault.
shared.walkable_mask = {
    layers = {
        floor = true,
        item = true,
        object = true,
        rail = true,
        water_tile = true,
        is_lower_object = true,
    },
}

-- Ingredient substitution for derived vault recipes. A buried concrete/brick
-- vault shouldn't be made of wood, so any "wood-like" ingredient in the twinned
-- pole recipe is rewritten to `wood_replacement`. Keyed by item name so overhaul
-- raw-wood items can be added here without touching the derivation logic. The
-- swap in data-final-fixes.lua is guarded on the replacement item existing, so a
-- mod that removes stone-brick simply leaves the wood ingredient in place.
shared.wood_like = { wood = true, log = true, ["treated-wood"] = true }
shared.wood_replacement = "stone-brick"

-- Fixed yellow "safety band" applied to the ring sprite layer on every tier, so a
-- placed vault is easy to spot on any terrain. The ring is a grayscale annulus
-- (graphics/entity/manhole-ring*.png); this tint colorizes it at runtime, exactly
-- as each tier's `tint` colorizes the grayscale plate. See data.lua.
shared.ring_tint = { r = 0.95, g = 0.80, b = 0.15 }

-- Wires are drawn -- copper and circuit both. The pole we deep-copy anchors its
-- wires at the TOP of a ~3-tile-tall mast, so inheriting those offsets would leave
-- them floating in mid-air above a flat plate. Re-anchor onto the cover instead:
-- `circuit_wire_spread` is the horizontal offset in tiles from the vault centre
-- (red right, green left; copper shares the red offset), and `circuit_wire_lift`
-- nudges them up the plate so the wire reads as sitting on the cover rather than
-- under it. Tuned per tier because the big vault's plate is 2x2.
shared.circuit_wire_lift = -0.1

-- One entry per vanilla pole we twin. `src` is the live pole prototype we copy
-- stats/recipe/tech from, so overhaul rebalances are inherited rather than hardcoded.
-- No substation twin: its identity is supply area, and it comes after big pole.
shared.tiers = {
    {
        key = "small",
        src = "small-electric-pole",
        -- Group the three vaults together right after the poles (a/b/c) and before
        -- the substation (d) in the energy-pipe-distribution subgroup, small->big.
        order = "a[energy]-cc[bpt-manhole]-a[small]",
        tint = { r = 0.90, g = 0.62, b = 0.34 }, -- copper (lightened for visibility)
        cover = "manhole-cover.png",
        cover_size = 64,
        ring = "manhole-ring.png",
        ring_size = 96,
        remnant = "manhole-remnant.png",
        remnant_size = 64,
        collision_box = { { -0.4, -0.4 }, { 0.4, 0.4 } }, -- 1x1
        selection_box = { { -0.5, -0.5 }, { 0.5, 0.5 } },
        circuit_wire_spread = 0.2,
    },
    {
        key = "medium",
        src = "medium-electric-pole",
        order = "a[energy]-cc[bpt-manhole]-b[medium]",
        tint = { r = 0.76, g = 0.55, b = 0.40 }, -- warm wood (lightened for visibility)
        cover = "manhole-cover.png",
        cover_size = 64,
        ring = "manhole-ring.png",
        ring_size = 96,
        remnant = "manhole-remnant.png",
        remnant_size = 64,
        collision_box = { { -0.4, -0.4 }, { 0.4, 0.4 } }, -- 1x1
        selection_box = { { -0.5, -0.5 }, { 0.5, 0.5 } },
        circuit_wire_spread = 0.2,
    },
    {
        key = "big",
        src = "big-electric-pole",
        order = "a[energy]-cc[bpt-manhole]-c[big]",
        tint = { r = 0.54, g = 0.59, b = 0.70 }, -- iron (lightened for visibility)
        cover = "manhole-cover-big.png",
        cover_size = 128,
        ring = "manhole-ring-big.png",
        ring_size = 192,
        remnant = "manhole-remnant-big.png",
        remnant_size = 128,
        collision_box = { { -0.9, -0.9 }, { 0.9, 0.9 } }, -- 2x2, mirrors big pole
        selection_box = { { -1, -1 }, { 1, 1 } },
        circuit_wire_spread = 0.4, -- wider plate, wider spread
    },
}

return shared
