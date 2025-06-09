
--- @class CompositeEntity
--- @field id uint32
--- @field entities flib.Array<LuaEntity>

local composite_entities = {}

local storage_name = 'composite_entities'

local function get_storage()
    local tbl = storage[storage_name]
    
    if not tbl then
        tbl = {}
        storage[storage_name] = tbl
    end

    return tbl
end

--- @return table<LuaEntity, CompositeEntity>
local function get_entity_lookup()
    local data = get_storage()
    local entity_lookup = data['entity_lookup']
    if not entity_lookup then
        entity_lookup = {}
        data['entity_lookup'] = entity_lookup
    end

    return entity_lookup
end

--- @return table<uint32, CompositeEntity>
local function get_composite_lookup()
    local data = get_storage()
    local composite_lookup = data['composite_lookup']
    if not composite_lookup then
        composite_lookup = {}
        data['composite_lookup'] = composite_lookup
    end

    return composite_lookup
end

---@return uint32
local function new_id()
    local data = get_storage()

    local free_list = data.free_ids
    if free_list and #free_list > 0 then
        return table.remove(free_list, #free_list)        
    end

    local next_id = data.next_id or 0
    data.next_id = next_id + 1

    return next_id
end

--- @param id uint32
local function release_id(id)    
    local data = get_storage()

    local free_list = data.free_ids
    if not free_list then
        free_list = {}
        data.free_ids = free_list
    end

    table.insert(free_list, id)
end

--- @param composite CompositeEntity
--- @param entity LuaEntity|flib.Array<LuaEntity>
--- @param entity_lookup table<LuaEntity, CompositeEntity>
local function add_internal(composite, entity, entity_lookup)
    local old = entity_lookup[entity.unit_number]
    if old == composite then
        return
    elseif old then
        error('Entity already part of composite')
    end

    table.insert(composite.entities, entity)
    entity_lookup[entity.unit_number] = composite
end

--- @param composite CompositeEntity
--- @param entity LuaEntity|flib.Array<LuaEntity>
--- @param entity_lookup table<LuaEntity, CompositeEntity>
local function remove_internal(composite, entity, entity_lookup)
    local index = table.find(composite.entities, entity)
    if index then
        table.remove(composite.entities, index)
    end

    entity_lookup[entity.unit_number] = nil
end

--- @param composite CompositeEntity
--- @param entity LuaEntity|flib.Array<LuaEntity>
function composite_entities.add(composite, entity)
    local entity_lookup = get_entity_lookup()
    
    if type(entity) == 'table' then
        for _,added in pairs(entity) do
            add_internal(composite, added, entity_lookup)
        end
    else
        add_internal(composite, entity, entity_lookup)
    end
end

--- @param composite CompositeEntity
--- @param entity LuaEntity|flib.Array<LuaEntity>
function composite_entities.remove(composite, entity)
    local entity_lookup = get_entity_lookup()
    
    if type(entity) == 'table' then
        for _,removed in pairs(entity) do
            remove_internal(composite, removed, entity_lookup)
        end
    else
        remove_internal(composite, entity, entity_lookup)
    end
end

--- @param entity LuaEntity?
--- @return CompositeEntity
function composite_entities.create(entity)
    local entity_lookup = get_entity_lookup()
    local composite_lookup = get_composite_lookup()
    
    if entity then
        if entity_lookup[entity.unit_number] then
            error('Entity already part of composite')
        end
    end

    --- @type CompositeEntity
    local composite = {
        id = new_id(),
        entities = {},
    }

    composite_lookup[composite.id] = composite
    
    if entity then
        add_internal(composite, entity, entity_lookup)
    end

    return composite
end

--- @param composite CompositeEntity
function composite_entities.destroy(composite)
    local entity_lookup = get_entity_lookup()
    local composite_lookup = get_composite_lookup()

    for _,entity in pairs(composite.entities) do
        entity_lookup[entity.unit_number] = nil
        entity.destroy()
    end
    composite.entities = {}

    composite_lookup[composite.id] = nil
    release_id(composite.id)
    composite.id = nil
end

--- @param entity LuaEntity
--- @return CompositeEntity?
function composite_entities.get_for_entity(entity)
    local entity_lookup = get_entity_lookup()
    return entity_lookup[entity.unit_number]
end

--- @param id uint32
--- @return CompositeEntity?
function composite_entities.get_by_id(id)
    local composite_lookup = get_composite_lookup()
    return composite_lookup[id]
end

return composite_entities
