
local name = 'egladil-electric-network-sensor'
local subgroup = 'egladil-combinators'

data:extend({
    meld.meld(
        table.deep_copy(data.raw['constant-combinator']['constant-combinator']),
        {
            type = 'constant-combinator',
            name = name,
            subgroup = subgroup,
            minable = { mining_time = 0.1, result = name},
        }
    ),
    meld.meld(
        table.deep_copy(data.raw['container']['steel-chest']),
        {
            type = 'proxy-container',
            name = name .. '-proxy',
            inventory_size = meld.delete(),
            hidden = true,
        }
    ),
    meld.meld(
        table.deep_copy(data.raw['item']['constant-combinator']),
        {
            type = 'item',
            name = name,
            subgroup = subgroup,
            place_result = name,
            icon = '__egladil-combinators__/graphics/icons/constant-combinator-h20.png',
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

recursive_replace_filename(
    data.raw['constant-combinator'][name].sprites,
    '__base__/graphics/entity/combinator/constant-combinator.png',
    '__egladil-combinators__/graphics/entity/constant-combinator-h20.png'
)
