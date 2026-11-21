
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
    meld.meld(
        table.deep_copy(data.raw['selector-combinator']['selector-combinator']),
        {
            type = 'selector-combinator',
            name = 'egladil-void-selector-combinator',
            hidden = true,
            hidden_in_factoriopedia = true,
            energy_source = meld.overwrite({type = 'void'}),
            heating_energy = meld.delete(),
        }
    ),
    meld.meld(
        table.deep_copy(data.raw['inserter']['bulk-inserter']),
        {
            type = 'inserter',
            name = 'egladil-void-bulk-inserter',
            hidden = true,
            hidden_in_factoriopedia = true,
            energy_source = meld.overwrite({type = 'void'}),
            heating_energy = meld.delete(),
            energy_per_movement = '1J',
            energy_per_rotation = '1J',
            extension_speed = 10,
            rotation_speed = 10,
            filter_count = 5,
            stack_size_bonus = 100,
            uses_inserter_stack_size_bonus = false,
        }
    ),
})
