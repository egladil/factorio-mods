
local name = 'egladil-energy-turret'
local order = 'z-b[turret]-h[egladil-turret]-b[' .. name .. ']'
local beam_name = 'egladil-energy-beam'

local circuit_connector = {}
for i=1,4 do
    table.insert(circuit_connector, table.deep_copy(data.raw['ammo-turret']['rocket-turret'].circuit_connector[1]))
end

local energy_turret = meld.meld(
    table.deep_copy(data.raw['electric-turret']['tesla-turret']),
    {
        name = name,
        order = order,
        minable = { mining_time = 0.1, result = name},
        rotation_speed = 0.01,
        energy_source = {
            type = 'electric',
            buffer_capacity = '40MJ',
            input_flow_limit = '50MW',
            drain = '1MW',
            usage_priority = 'primary-input'
        },
        turret_base_has_direction = true,
        circuit_connector = circuit_connector,
    }
)

energy_turret.attack_parameters = {
    type = 'beam',
    cooldown = 40,
    range = 32,
    min_range = 12,
    turn_range = 7.0/24.0,
    range_mode = 'center-to-bounding-box',
    source_direction_count = 64,
    source_offset = {0, -0.55},
    damage_modifier = 10,
    ammo_category = 'laser',
    ammo_type = {
        energy_consumption = '25MJ',
        action = {
            type = 'direct',
            action_delivery = {
                type = 'beam',
                beam = beam_name,
                max_length = 45,
                duration = 40,
                source_offset = {0, -2.6},
            },
        },
    }
}

local beam = meld.meld(
    table.deep_copy(data.raw['beam']['laser-beam']),
    {
        name = beam_name,
    }
)

local function update_beam_gfx(data)
    if not data.filename then
        for _, sub in pairs(data) do
            update_beam_gfx(sub)
        end
        return
    end

    data.scale = 1
    data.tint = {0.3, 0.05, 0.5}
end

update_beam_gfx(beam.graphics_set)

data:extend({
    energy_turret,
    beam,
    meld.meld(
        table.deep_copy(data.raw['item']['tesla-turret']),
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
            {type='item', name='laser-turret', amount=5},
            {type='item', name='promethium-asteroid-chunk', amount=3}
        },
        results = {{type='item', name=name, amount=1}}
    },
    {
        type = 'technology',
        name = name,
        icon = '__space-age__/graphics/technology/tesla-weapons.png',
        icon_size = 256,
        effects = {
            {
                type = 'unlock-recipe',
                recipe = name,
            },
        },
        prerequisites = {'laser-turret', 'promethium-science-pack'},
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
