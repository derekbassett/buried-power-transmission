-- buried-power-transmission :: data stage
-- Twins the three vanilla electric poles as drive-over "manhole vaults".
-- Stats are copied from the live pole prototype (never hardcoded); recipes and
-- technology unlocks are derived in data-final-fixes.lua. No control.lua, ever.

local shared = require("manhole-shared")

local function tier_icons(cfg)
    return { { icon = shared.mod .. "/graphics/icons/manhole.png", icon_size = 64, tint = cfg.tint } }
end

for _, cfg in ipairs(shared.tiers) do
    local name = shared.name(cfg.key)

    -- Copy the live pole so we inherit maximum_wire_distance, max_health,
    -- connection_points (wire anchor offsets), sounds, flags, subgroup, etc.
    local entity = table.deepcopy(data.raw["electric-pole"][cfg.src])
    local item = table.deepcopy(data.raw["item"][cfg.src])

    ----------------------------------------------------------------------------
    -- Entity
    ----------------------------------------------------------------------------
    entity.name = name
    entity.icon = nil
    entity.icon_size = nil
    entity.icons = tier_icons(cfg)
    entity.minable = { mining_time = (entity.minable and entity.minable.mining_time) or 0.1, result = name }
    entity.corpse = name .. "-remnants"

    -- Transmission only. A real pole/substation is still required to deliver
    -- power at the destination. Do not "helpfully" add supply area.
    entity.supply_area_distance = 0

    entity.collision_box = cfg.collision_box
    entity.selection_box = cfg.selection_box
    entity.collision_mask = table.deepcopy(shared.walkable_mask)

    -- Wires stay visible. Burying the entity is the point of the mod; hiding the
    -- wires on top of that left power and circuit runs impossible to trace or debug
    -- across a field of vaults.
    entity.draw_copper_wires = true
    entity.draw_circuit_wires = true

    -- Clean up inherited fields that don't fit a flat, standalone vault.
    entity.next_upgrade = nil
    entity.fast_replaceable_group = nil
    entity.water_reflection = nil
    entity.drawing_box_vertical_extension = nil

    -- Flat manhole cover sprite (placeholder art; see ATTRIBUTION.md).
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

    -- Factorio requires the wire-position count to equal the picture variation
    -- count. Our cover is a single non-rotating variation, so keep exactly one
    -- connection point (the source pole ships several for its rotated graphics).
    entity.connection_points = { entity.connection_points[1] }

    -- Re-anchor every wire onto the plate. The inherited offsets point at the top of
    -- the source pole's mast (roughly 2.5-3.3 tiles up), which would leave the wires
    -- floating above a flat cover. Copper is re-anchored too, since it is drawn. The
    -- shadow offsets are set to match the wire offsets: a wire lying on the ground
    -- casts no displaced shadow.
    local point = entity.connection_points[1]
    if point.wire then
        local spread, lift = cfg.circuit_wire_spread, shared.circuit_wire_lift
        point.wire.copper = { spread, lift }
        point.wire.red = { spread, lift }
        point.wire.green = { -spread, lift }
        if point.shadow then
            point.shadow.copper = { spread, lift }
            point.shadow.red = { spread, lift }
            point.shadow.green = { -spread, lift }
        end
    end

    ----------------------------------------------------------------------------
    -- Item
    ----------------------------------------------------------------------------
    item.name = name
    item.icon = nil
    item.icon_size = nil
    item.icons = tier_icons(cfg)
    item.place_result = name
    item.order = cfg.order -- grouped after the poles; see manhole-shared.lua

    ----------------------------------------------------------------------------
    -- Remnant corpse (reuses the cover art with a crack overlay)
    ----------------------------------------------------------------------------
    local corpse = {
        type = "corpse",
        name = name .. "-remnants",
        icons = tier_icons(cfg),
        flags = { "placeable-neutral", "not-on-map" },
        selectable_in_game = false,
        time_before_removed = 60 * 60 * 15, -- 15 minutes, matches pole remnants
        final_render_layer = "remnants",
        selection_box = cfg.selection_box,
        animation = {
            layers = {
                {
                    filename = shared.mod .. "/graphics/entity/" .. cfg.remnant,
                    priority = "extra-high",
                    width = cfg.remnant_size,
                    height = cfg.remnant_size,
                    scale = 0.5,
                    tint = cfg.tint,
                    direction_count = 1,
                },
            },
        },
    }

    data:extend({ entity, item, corpse })
end
