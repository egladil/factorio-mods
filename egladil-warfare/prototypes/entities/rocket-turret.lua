
local name = 'egladil-rocket-turret'
local order = 'z-b[turret]-h[egladil-turret]-c[' .. name .. ']'

local circuit_connector = {}
for i=1,4 do
    table.insert(circuit_connector, table.deep_copy(data.raw['ammo-turret']['rocket-turret'].circuit_connector[1]))
end

data:extend({
    meld.meld(
        table.deep_copy(data.raw['ammo-turret']['rocket-turret']),
        {
            name = name,
            order = order,
            minable = { mining_time = 0.1, result = name},
            --flags = {'placeable-player', 'player-creation', 'building-direction-8-way'},
            attack_parameters = {
                range = 60,
                min_range = 30,
                turn_range = 1.0/9.0,
                cooldown = 50,
            },
            turret_base_has_direction = true,
            circuit_connector = circuit_connector,
        }
    ),
    meld.meld(
        table.deep_copy(data.raw['item']['rocket-turret']),
        {
            type = 'item',
            name = name,
            order = order,
            place_result = name,
        }
    ),
    {
        type = 'recipe',
        name = name,
        energy_required = 5.0,
        enabled = false,
        ingredients = {
            {type='item', name='rocket-turret', amount=1},
            {type='item', name='promethium-asteroid-chunk', amount=5}
        },
        results = {{type='item', name=name, amount=1}}
    },
    {
        type = 'technology',
        name = name,
        icon = '__space-age__/graphics/technology/rocket-turret.png',
        icon_size = 256,
        effects = {
            {
                type = 'unlock-recipe',
                recipe = name,
            },
        },
        prerequisites = {'rocket-turret', 'promethium-science-pack'},
        unit = {
            ingredients = {
                {'automation-science-pack', 1},
                {'logistic-science-pack', 1},
                {'military-science-pack', 1},
                {'chemical-science-pack', 1},
                {'production-science-pack', 1},
                {'utility-science-pack', 1},
                {'space-science-pack', 1},
                {'metallurgic-science-pack', 1},
                {'electromagnetic-science-pack', 1},
                {'agricultural-science-pack', 1},
                {'cryogenic-science-pack', 1},
                {'promethium-science-pack', 1}
            },
            time = 60,
            count = 500
        }
    },
})
