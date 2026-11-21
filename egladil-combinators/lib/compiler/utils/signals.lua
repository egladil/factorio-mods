local utils = {}

--- @type {type: SignalIDType, key: string, tag: string?}[]
utils.signal_search_order = {
    {type = 'item', key = 'item', tag = 'item'},
    {type = 'fluid', key = 'fluid', tag = 'fluid'},
    {type = 'virtual', key = 'virtual_signal', tag = 'virtual-signal'},
    {type = 'entity', key = 'entity', tag = 'entity'},
    {type = 'recipe', key = 'recipe', tag = 'recipe'},
    {type = 'space-location', key = 'space_location', tag = 'space-location'},
    {type = 'space-location', key = 'space_location', tag = 'planet'},
    {type = 'asteroid-chunk', key = 'asteroid_chunk'},
    {type = 'quality', key = 'quality', tag = 'quality'},
}

--- @type table<SignalIDType, {type: SignalIDType, key: string, tag: string?}>
utils.signal_to_entry = {}
--- @type table<string, {type: SignalIDType, key: string, tag: string?}>
utils.tag_to_signal_entry = {}
for _, entry in pairs(utils.signal_search_order) do
    utils.signal_to_entry[entry.type] = entry
    if entry.tag then
        utils.tag_to_signal_entry[entry.tag] = entry
    end
end

return utils
