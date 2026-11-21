
local name = 'egladil-robo-hub'

data:extend({
    meld.meld(
        table.deep_copy(data.raw['space-platform-hub']['space-platform-hub']),
        {
            type = 'space-platform-hub',
            name = name,
            minable = { mining_time = 0.1, result = name},
        }
    ),
    meld.meld(
        table.deep_copy(data.raw['item']['space-platform-hub']),
        {
            type = 'item',
            name = name,
            place_result = name,
        }
    ),
    meld.meld(
        table.deep_copy(data.raw['space-platform-starter-pack']['space-platform-starter-pack']),
        {
            type = 'space-platform-starter-pack',
            name = name .. '-starter-pack',
            trigger = meld.overwrite({
                {
                    type = 'direct',
                    action_delivery = {
                        type = 'instant',
                        source_effects = {
                            {
                                type = 'create-entity',
                                entity_name = name,
                                trigger_created_entity = true,
                            },
                        },
                    },
                },
            }),
        }
    ),
    {
        type = 'recipe',
        name = name .. '-starter-pack',
        energy_required = 1.0,
        enabled = false,
        ingredients = {
            {type='item', name='space-platform-starter-pack', amount=1},
            {type='item', name='roboport', amount=1}
        },
        results = {{type='item', name=name .. '-starter-pack', amount=1}}
    },
    meld.meld(
        table.deep_copy(data.raw['roboport']['roboport']),
        {
            type = 'roboport',
            name = name .. '-roboport',
            icon = data.raw['space-platform-hub']['space-platform-hub'].icon,
            hidden = true,
            hidden_in_factoriopedia = false,
            flags = meld.append({'not-upgradable'}),
            fast_replaceable_group = meld.delete(),
            collision_box = meld.delete(),
            collision_mask = meld.delete(),
            selection_box = meld.delete(),
            heating_energy = meld.delete(),
            next_upgrade = meld.delete(),
            minable = meld.delete(),
            base = meld.delete(),
            base_patch = meld.delete(),
            base_animation = meld.delete(),
            door_animation_up = {
                shift = position.add(data.raw['roboport']['roboport'].door_animation_up.shift, {1.75, 1.75}),
            },
            door_animation_down = {
                shift = position.add(data.raw['roboport']['roboport'].door_animation_down.shift, {1.75, 1.75}),
            },
            energy_source = meld.overwrite({
                type = 'electric',
                usage_priority = 'secondary-input',
                input_flow_limit = '500MW',
                buffer_capacity = '10GJ',
            }),
            -- recharge_minimum = '40MJ',
            energy_usage = '1MW',
            charging_energy = '10MW',
            charging_station_count = 25,
            charging_offsets = meld.delete(),
            logistics_radius = 512,
            construction_radius = 512,
            stationing_offset = {1.75, 1.75},
        }
    ),
})
