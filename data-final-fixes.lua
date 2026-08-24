-- buried-power-transmission :: data-final-fixes stage
-- Runs after every other mod's data/data-updates, so we inherit whatever the
-- final balance of the vanilla poles is (vanilla, Space Age, or an overhaul like
-- Pyanodon that relocates the pole techs). Everything here is generic: we key off
-- the live pole prototypes and recipes, never off hardcoded numbers or mod names.

local shared = require("manhole-shared")

-- Maps a vanilla pole recipe name -> the manhole recipe that should ride along
-- with it wherever it is unlocked. Populated as we create recipes below.
local pole_recipe_to_manhole = {}

for _, cfg in ipairs(shared.tiers) do
    local name = shared.name(cfg.key)
    local manhole = data.raw["electric-pole"][name]
    local pole = data.raw["electric-pole"][cfg.src]

    -- Inherit the (possibly rebalanced) pole stats so overhauls carry over.
    if manhole and pole then
        manhole.maximum_wire_distance = pole.maximum_wire_distance
        manhole.max_health = pole.max_health
    end

    -- Derive the recipe from the live pole recipe: same ingredients, same
    -- category/energy, just producing the manhole item instead.
    local pole_recipe = data.raw.recipe[cfg.src]
    if pole_recipe and data.raw.item[name] then
        local recipe = table.deepcopy(pole_recipe) --[[@as data.RecipePrototype]]
        recipe.name = name

        -- Swap wood-like ingredients for stone brick: a buried vault is masonry,
        -- not a wooden pole. Per-ingredient and guarded on the replacement item
        -- existing, so poles without wood (medium/big) and mods without stone
        -- brick are left untouched. Ingredients are 2.0 {type,name,amount} tables.
        if data.raw.item[shared.wood_replacement] then
            for _, ingredient in ipairs(recipe.ingredients or {}) do
                if shared.wood_like[ingredient.name] then
                    ingredient.name = shared.wood_replacement
                end
            end
        end

        recipe.localised_name = nil
        recipe.icon = nil
        recipe.icon_size = nil
        recipe.icons = { { icon = shared.mod .. "/graphics/icons/manhole.png", icon_size = 64, tint = cfg.tint } }
        recipe.main_product = nil
        recipe.results = { { type = "item", name = name, amount = 1 } }
        -- Leave recipe.order/subgroup unset so the recipe inherits them from its
        -- product (the vault item). Vanilla pole recipes have no explicit order, so
        -- setting one here previously collapsed all three to the same value and
        -- sorted them (by name) ahead of the poles.
        -- If the pole recipe is craftable from game start, so is the manhole.
        recipe.enabled = pole_recipe.enabled

        data:extend({ recipe })
        pole_recipe_to_manhole[cfg.src] = name
    end
end

-- Mirror technology unlocks by scanning, not by naming techs. Wherever a tech
-- unlocks a vanilla pole recipe, add the matching manhole unlock to that same
-- tech. This works unmodified under Pyanodon (which moves the pole techs around).
for _, tech in pairs(data.raw.technology) do
    if tech.effects then
        local additions = {}
        for _, effect in ipairs(tech.effects) do
            if effect.type == "unlock-recipe" then
                local manhole_recipe = pole_recipe_to_manhole[effect.recipe]
                if manhole_recipe then
                    additions[#additions + 1] = { type = "unlock-recipe", recipe = manhole_recipe }
                end
            end
        end
        for _, effect in ipairs(additions) do
            tech.effects[#tech.effects + 1] = effect
        end
    end
end
