
if mods['cargo-ships'] then
    if mods['elevated-rails'] then
        if not data.raw['technology']['rail-support-foundations'] then
            log('Adding rail support foundations')

            local prerequisites = {'elevated-rail', 'space-science-pack'}
            if mods['cargo-ships'] then
                table.insert(prerequisites, 'logistics-5')
            else
                table.insert(prerequisites, 'logistics-3')
            end

            data:extend({
                {
                    type = 'technology',
                    name = 'rail-support-foundations',
                    icon = '__elevated-rails__/graphics/technology/elevated-rail.png',
                    icon_size = 256,
                    effects =
                    {
                    {
                        type = 'rail-support-on-deep-oil-ocean',
                        modifier = true
                    }
                    },
                    prerequisites = prerequisites,
                    unit =
                    {
                    count = 2000,
                    ingredients =
                    {
                        {'automation-science-pack', 1},
                        {'logistic-science-pack', 1},
                        {'chemical-science-pack', 1},
                        {'production-science-pack', 1},
                        {'utility-science-pack', 1},
                        {'space-science-pack', 1},
                    },
                    time = 30
                    }
                },
            })
        end
    end

    local deep_water = {
        ['deepwater'] = true,
        ['deepwater-green'] = true,
    }

    for name,_ in pairs(deep_water) do
        local tile = data.raw['tile'][name]
        if tile then
            log('Modifying tile ' .. name)
            local mask = tile.collision_mask or {layers={}}
            mask.layers['rail_support'] = true
            tile.collision_mask = mask
        end
    end

    local landfill = {
        'landfill',
    }

    for _, name in pairs(landfill) do
        local item = data.raw['item'][name]
        if item then
            log('Modifying item ' .. name)
            local condition = {}
            for _,value in pairs(item.place_as_tile.tile_condition or {}) do
                if not deep_water[value] then
                    table.insert(condition, value)
                end
            end
            item.place_as_tile.tile_condition = condition
        end
    end
end
