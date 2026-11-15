
--- @param prototype data.TechnologyPrototype
--- @return LocalisedString
local function get_name(prototype)
    if prototype.localised_name then
        return prototype.localised_name
    end

    local name = prototype.name:gsub('-%d+$', '')
    return {('%s-name.%s'):format(prototype.type, name)}
end

--- @param prototype data.TechnologyPrototype
--- @return string
local function get_subgroup(prototype)
    if prototype.max_level == 'infinite' then
        return 'egladil-infinite-research-signal'
    else
        return 'egladil-research-signal'
    end
end

signal_utils.add_signal_prototypes(data.raw['technology'], {}, nil, get_name, get_subgroup)
