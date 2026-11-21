
local name = 'egladil-stack-combinator'
local subgroup = 'egladil-combinators'

local selector_combinator = data.raw['selector-combinator']['selector-combinator']

local combinator = meld.meld(
    table.deep_copy(data.raw['arithmetic-combinator']['arithmetic-combinator']),
    {
        type = 'arithmetic-combinator',
        name = name,
        subgroup = subgroup,
        minable = meld.overwrite({ mining_time = 0.1, result = name}),
        fast_replaceable_group = name,
        sprites = meld.overwrite(table.deep_copy(selector_combinator.sprites)),
        activity_led_sprites = meld.overwrite(table.deep_copy(selector_combinator.activity_led_sprites)),
        plus_symbol_sprites = meld.overwrite(table.deep_copy(selector_combinator.stack_size_sprites)),
        minus_symbol_sprites = meld.overwrite(table.deep_copy(selector_combinator.stack_size_sprites)),
        multiply_symbol_sprites = meld.overwrite(table.deep_copy(selector_combinator.stack_size_sprites)),
        divide_symbol_sprites = meld.overwrite(table.deep_copy(selector_combinator.stack_size_sprites)),
        modulo_symbol_sprites = meld.overwrite(table.deep_copy(selector_combinator.stack_size_sprites)),
        power_symbol_sprites = meld.overwrite(table.deep_copy(selector_combinator.stack_size_sprites)),
        left_shift_symbol_sprites = meld.overwrite(table.deep_copy(selector_combinator.stack_size_sprites)),
        right_shift_symbol_sprites = meld.overwrite(table.deep_copy(selector_combinator.stack_size_sprites)),
        and_symbol_sprites = meld.overwrite(table.deep_copy(selector_combinator.stack_size_sprites)),
        or_symbol_sprites = meld.overwrite(table.deep_copy(selector_combinator.stack_size_sprites)),
        xor_symbol_sprites = meld.overwrite(table.deep_copy(selector_combinator.stack_size_sprites)),
    }
)

recursive_replace_filename(
    combinator.sprites,
    '__base__/graphics/entity/combinator/selector-combinator.png',
    '__egladil-combinators__/graphics/entity/selector-combinator-h20.png'
)

data:extend({
    combinator,
    meld.meld(
        table.deep_copy(data.raw['item']['arithmetic-combinator']),
        {
            type = 'item',
            name = name,
            subgroup = subgroup,
            place_result = name,
            icon = '__egladil-combinators__/graphics/icons/selector-combinator-h20.png',
        }
    ),
    {
        type = 'recipe',
        name = name,
        subgroup = subgroup,
        energy_required = 1.0,
        enabled = false,
        ingredients = {
            {type='item', name='decider-combinator', amount=1},
            {type='item', name='electronic-circuit', amount=5}
        },
        results = {{type='item', name=name, amount=1}}
    },
})

local combinator = data.raw['arithmetic-combinator'][name]
