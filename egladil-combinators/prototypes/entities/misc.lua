
--- @param args flib.Array<AnyPrototype>
local function extend(args)
    for _,prototype in pairs(args) do
        local by_type = data.raw[prototype.type]
        if not by_type or not by_type[prototype.name] then
            data:extend({prototype})
        end
    end
end

extend({
    meld.meld(
        table.deep_copy(data.raw['container']['steel-chest']),
        {
            type = 'proxy-container',
            name = 'egladil-proxy-container',
            inventory_size = meld.delete(),
            hidden = true,
            hidden_in_factoriopedia = true,
        }
    ),
    meld.meld(
        table.deep_copy(data.raw['arithmetic-combinator']['arithmetic-combinator']),
        {
            type = 'arithmetic-combinator',
            name = 'egladil-void-arithmetic-combinator',
            hidden = true,
            hidden_in_factoriopedia = true,
            energy_source = meld.overwrite({type = 'void'}),
            heating_energy = meld.delete(),
        }
    ),
    meld.meld(
        table.deep_copy(data.raw['decider-combinator']['decider-combinator']),
        {
            type = 'decider-combinator',
            name = 'egladil-void-decider-combinator',
            hidden = true,
            hidden_in_factoriopedia = true,
            energy_source = meld.overwrite({type = 'void'}),
            heating_energy = meld.delete(),
        }
    ),
})

local void_entities = {
    ['egladil-void-arithmetic-combinator'] = {type='arithmetic-combinator', name='arithmetic-combinator'},
    ['egladil-void-decider-combinator'] = {type= 'decider-combinator', name='decider-combinator'},
    ['egladil-void-selector-combinator'] = {type='selector-combinator', name='selector-combinator'},
}

for target, source in pairs(void_entities) do
    extend({
        meld.meld(
            table.deep_copy(data.raw[source.type][source.name]),
            {
                name = target,
                hidden = true,
                hidden_in_factoriopedia = true,
                energy_source = meld.overwrite({type = 'void'}),
                heating_energy = meld.delete(),
                minable =  meld.overwrite({mining_time = 0.1, result = target}),
            }
        ),
        meld.meld(
            table.deep_copy(data.raw['item'][source.name]),
            {
                name = target,
                place_result = target,
            }
        )
    })
end
