
local prototype_util = require('__flib__.prototypes')

local localisation = {}

---@param source data.ItemPrototype|data.FluidPrototype|data.EntityPrototype|data.EquipmentPrototype|data.TilePrototype
---@return data.LocalisedString
function localisation.get_localised_name(source)
    if source.localised_name then
        return source.localised_name    
    elseif source.place_result then
        local entity = prototype_util.get('entity', source.place_result) --[[@as data.EntityPrototype]]
        return localisation.get_localised_name(entity)
    elseif source.place_as_equipment_result then
        local entity = prototype_util.get('equipment', source.place_as_equipment_result) --[[@as data.EquipmentPrototype]]
        return localisation.get_localised_name(entity)
    elseif source.place_as_tile then
        local entity = prototype_util.get('tile', source.place_as_tile.result) --[[@as data.TilePrototype]]
        return localisation.get_localised_name(entity)
    end
    
    local type = source.type
    if type == 'unit' or type == 'spider-unit' then
        type = 'entity'
    end

    return {type .. '-name.' .. source.name}
end

return localisation
