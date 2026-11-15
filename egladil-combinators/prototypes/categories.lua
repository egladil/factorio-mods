
local item_group = (mods['SchallCircuitGroup'] or mods['khaoscircuitrygroup']) and data.raw['item-subgroup']['circuit-combinator-constant'] or data.raw['item-subgroup']['circuit-network']

data.extend({
    {
        type = 'item-subgroup',
        name = 'egladil-combinators',
        group = item_group.group,
        order = item_group.order .. '-a'
    },
    {
        type = 'item-subgroup',
        name = 'egladil-surface-property',
        group = 'signals',
        order = 'k',
    },
    {
        type = 'item-group',
        name = 'egladil-research-signals',
        order = 'h',
        icon = '__base__/graphics/icons/automation-science-pack.png'
    },
    {
        type = 'item-subgroup',
        name = 'egladil-infinite-research-signal',
        group = 'egladil-research-signals',
        order = 'a',
    },
    {
        type = 'item-subgroup',
        name = 'egladil-research-signal',
        group = 'egladil-research-signals',
        order = 'b',
    },
})
