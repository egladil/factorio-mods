
if not feature_flags.space_travel then
    return
end

--- @param prototype data.Prototype
--- @return LocalisedString?
local function make_name(prototype)
    local from = data.raw['space-location'][prototype.from]
    local to = data.raw['space-location'][prototype.to]
    return prototype.localised_name or {
        'space-connection-name',
        from and from.localised_name or {'space-location-name.' .. prototype.from},
        to and to.localised_name or {'space-location-name.' .. prototype.to},
    }
end

signal_utils.add_signal_prototypes(
    data.raw['space-connection'],
    {
        hidden_in_factoriopedia = true,
    },
    nil, make_name)

local platform = data.raw['surface']['space-platform']
if platform and not data.raw['virtual-signal']['space-platform'] then
    data:extend({
        meld.meld(
            table.deep_copy(platform),
            {
                type = 'virtual-signal',
                surface_properties = meld.delete(),
                hidden_in_factoriopedia = true,
                localised_name = platform.localised_name or {'surface-name.space-platform'}
            }
        )
    })
end
