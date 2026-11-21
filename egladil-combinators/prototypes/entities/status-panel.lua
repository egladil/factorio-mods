
local name = 'egladil-status-panel'
local subgroup = 'egladil-combinators'

local wire_position = {0.5, 1.5}

data:extend({
    meld.meld(
        table.deep_copy(data.raw['constant-combinator']['constant-combinator']),
        {
            type = 'constant-combinator',
            name = name,
            icon = '__egladil-combinators__/graphics/icons/status-panel.png',
            subgroup = subgroup,
            minable = { mining_time = 0.1, result = name},
            flags = meld.append({'not-rotatable'}),
            collision_box = {{-0.35, -1.35}, {0.35, 1.35}},
            selection_box = {{-0.5, -1.5}, {0.5, 1.5}},
            sprites = meld.overwrite({
                filename = '__egladil-combinators__/graphics/entity/status-panel.png',
                size = {66, 194},
                scale = 0.5,
                shift = util.by_pixel(0, 0),
            }),
            circuit_wire_connection_points = meld.overwrite({
                {
                    shadow = {red = wire_position, green = wire_position},
                    wire = {red = wire_position, green = wire_position},
                },
                {
                    shadow = {red = wire_position, green = wire_position},
                    wire = {red = wire_position, green = wire_position},
                },
                {
                    shadow = {red = wire_position, green = wire_position},
                    wire = {red = wire_position, green = wire_position},
                },
                {
                    shadow = {red = wire_position, green = wire_position},
                    wire = {red = wire_position, green = wire_position},
                },
            }),
        }
    ),
    meld.meld(
        table.deep_copy(data.raw['item']['constant-combinator']),
        {
            type = 'item',
            name = name,
            subgroup = subgroup,
            place_result = name,
            icon = '__egladil-combinators__/graphics/icons/status-panel.png',
        }
    ),
    {
        type = 'recipe',
        name = name,
        subgroup = subgroup,
        energy_required = 1.0,
        enabled = false,
        ingredients = {
            {type='item', name='constant-combinator', amount=1},
            {type='item', name='electronic-circuit', amount=5}
        },
        results = {{type='item', name=name, amount=1}}
    },
})

for i=1,3 do
    data:extend({
        {
            type = 'lamp',
            name = ('%s-line-%d'):format(name, i),
            energy_source = {type = 'void'},
            energy_usage_per_tick = '1W',
            flags = {'placeable-off-grid', 'not-on-map', 'not-blueprintable', 'not-deconstructable', 'not-upgradable', 'no-copy-paste', 'not-in-kill-statistics'},
            picture_on = {
                filename = '__egladil-combinators__/graphics/entity/status-panel-line.png',
                priority = 'high',
                size = {54, 4},
                shift = position.add(util.by_pixel(0, 0), {0, 1 - i}),
                scale = 0.5,
            },
        },
    })
end

recursive_replace_filename(
    data.raw['constant-combinator'][name].sprites,
    '__base__/graphics/entity/combinator/constant-combinator.png',
    '__egladil-combinators__/graphics/entity/constant-combinator-h320.png'
)
