
if not feature_flags.space_travel then
    return
end

local name = 'egladil-platform-combinator'
local subgroup = 'egladil-combinators'

local selector_combinator = data.raw['selector-combinator']['selector-combinator']
local platform = data.raw['surface']['space-platform']

local display_scale = 0.125

local display_sprites = {
    north = {
        scale = display_scale,
        filename = platform.icon,
        x = 0,
        y = 0,
        width = 64,
        height = 64,
        shift = util.by_pixel(0, -4.5)
    },
    east = {
        scale = display_scale,
        filename = platform.icon,
        x = 0,
        y = 0,
        width = 64,
        height = 64,
        shift = util.by_pixel(0, -10.5)
    },
    south = {
        scale = display_scale,
        filename = platform.icon,
        x = 0,
        y = 0,
        width = 64,
        height = 64,
        shift = util.by_pixel(0, -4.5)
    },
    west = {
        scale = display_scale,
        filename = platform.icon,
        x = 0,
        y = 0,
        width = 64,
        height = 64,
        shift = util.by_pixel(0, -10.5)
    },
}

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
        plus_symbol_sprites = meld.overwrite(table.deep_copy(display_sprites)),
        minus_symbol_sprites = meld.overwrite(table.deep_copy(display_sprites)),
        multiply_symbol_sprites = meld.overwrite(table.deep_copy(display_sprites)),
        divide_symbol_sprites = meld.overwrite(table.deep_copy(display_sprites)),
        modulo_symbol_sprites = meld.overwrite(table.deep_copy(display_sprites)),
        power_symbol_sprites = meld.overwrite(table.deep_copy(display_sprites)),
        left_shift_symbol_sprites = meld.overwrite(table.deep_copy(display_sprites)),
        right_shift_symbol_sprites = meld.overwrite(table.deep_copy(display_sprites)),
        and_symbol_sprites = meld.overwrite(table.deep_copy(display_sprites)),
        or_symbol_sprites = meld.overwrite(table.deep_copy(display_sprites)),
        xor_symbol_sprites = meld.overwrite(table.deep_copy(display_sprites)),
    }
)

recursive_replace_filename(
    combinator.sprites,
    '__base__/graphics/entity/combinator/selector-combinator.png',
    '__egladil-combinators__/graphics/entity/selector-combinator-h220.png'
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
            icon = '__egladil-combinators__/graphics/icons/selector-combinator-h220.png',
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
