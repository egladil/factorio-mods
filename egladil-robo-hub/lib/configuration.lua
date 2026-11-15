
local configuration = {}

local storage_name = 'egladil-combinators-configuration'

--- @param entity LuaEntity
--- @return table
function configuration.get(entity)
    local data = storage[storage_name]
    if not data then
        data = {}
        storage[storage_name] = data
    end

    local config = data[entity.unit_number]
    if not config then
        config = {}
        data[entity.unit_number] = config
    end

    return config
end

--- @param entity LuaEntity
function configuration.remove(entity)
    local data = storage[storage_name]
    if not data then
        return
    end

    data[entity.unit_number] = nil
end

return configuration
