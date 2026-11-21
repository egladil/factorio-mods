
local base_name = 'egladil-space-'
local variants = {
    'passive-provider-chest',
    'active-provider-chest',
    'storage-chest',
    'buffer-chest',
    'requester-chest',
}
local subgroup_name = 'egladil-space-chests'

for _,variant in pairs(variants) do
    local original_chest = data.raw['logistic-container'][variant]
    local original_item = data.raw['item'][variant]

    local name = base_name .. variant
    local new_chest = meld.meld(table.deep_copy(original_chest), {
        type = 'logistic-container',
        name = name,
        subgroup = subgroup_name,
        minable = { mining_time = 0.1, result = name},
        inventory_size = 1,
        inventory_type = 'normal',
        surface_conditions = meld.overwrite({
            {
                property = 'gravity',
                min = 0,
                max = 0,
            }
        })
    })
    assert(new_chest.robot_door and new_chest.robot_door.animation, 'logistic chest ' .. variant .. ' has no robot_door.animation')
    recursive_replace_filename(
        new_chest,
        ('__base__/graphics/entity/logistic-chest/%s.png'):format(variant),
        ('__egladil-robo-hub__/graphics/entity/%s.png'):format(variant)
    )

    data:extend({
        new_chest,
        meld.meld(table.deep_copy(original_item), {
            type = 'item',
            name = name,
            subgroup = subgroup_name,
            place_result = name,
            icon = ('__egladil-robo-hub__/graphics/icons/%s.png'):format(variant),
            stack_size = 10,
        }),
        {
            type = 'recipe',
            name = name,
            energy_required = 1.0,
            enabled = false,
            ingredients = {
                {type='item', name=variant, amount=1},
                {type='item', name='space-platform-foundation', amount=1},
            },
            results = {{type='item', name=name, amount=1}},
        },
    })
end
