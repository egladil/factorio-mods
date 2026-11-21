local table = require('__egladil-lib__.lib.table')
local position = require('__flib__.position')
local math = require('__egladil-lib__.lib.math')
local composite_entities = require('__egladil-lib__.lib.composite_entities')

local surface_name = 'egladil-hidden-robo-hub'

--- @class HiddenCompositeFunctions
--- @field new_id fun(): uint32
--- @field release_id fun(uint32)
--- @field get_surface fun(): LuaSurface
--- @field create_entity fun(composite: CompositeEntity, id: uint32, entity_data: table): LuaEntity

--- @class HiddenCompositeData
--- @field offset integer
--- @field width integer
--- @field height integer
--- @field next_id uint32
--- @field free_ids flib.Array<uint32>

local function get_main_storage()
    local main = storage['hidden-composites']
    if not main then
        main = {}
        storage['hidden-composites'] = main
    end

    return main
end

--- @param name string
--- @return HiddenCompositeData
local function get_storage(name)
    local main = get_main_storage()

    local tbl = main[name]
    if not tbl then
        tbl = {}
        main[name] = tbl
    end

    return tbl
end

--- @param data HiddenCompositeData
--- @return uint32
local function new_id(data)
    local free_list = data.free_ids
    if free_list and #free_list > 0 then
        return table.remove(free_list, #free_list)
    end

    local next_id = data.next_id or 1
    data.next_id = next_id + 1

    return next_id
end

--- @param data HiddenCompositeData
--- @param id uint32
local function release_id(data, id)
    if id == 0 then
        return
    end

    local surface = game.surfaces[surface_name]
    if surface and data.width and data.width > 0 and data.height and data.height > 0 then
        local cx = id * data.width
        local cy = data.offset or 0
        local entities = surface.find_entities_filtered{
            area = {
                {cx - data.width / 2, cy - data.height / 2},
                {cx + data.width / 2, cy + data.height / 2},
            },
        }
        for _, leftover in pairs(entities) do
            if leftover.valid then
                local owner = composite_entities.get_for_entity(leftover)
                if owner then
                    composite_entities.remove(owner, leftover)
                end
                leftover.destroy()
            end
        end
    end

    local free_list = data.free_ids
    if not free_list then
        free_list = {}
        data.free_ids = free_list
    end

    table.insert(free_list, id)
end

--- @return LuaSurface
local function get_surface()
    local surface = game.surfaces[surface_name]
    if surface then
        return surface
    end

    local nauvis = game.surfaces[1]
    local nauvis_settings = nauvis.map_gen_settings

    --- @type MapGenSettings
    local settings = {
        autoplace_controls = {},
        default_enable_all_autoplace_controls = false,
        autoplace_settings = {
            tile = {
                treat_missing_as_default = false,
            },
            entity = {
                treat_missing_as_default = false,
            },
            decorative = {
                treat_missing_as_default = false,
            },
        },
        seed = 0,
        width = 0,
        height = 0,
        starting_area = 'none',
        starting_points = {{x = 0, y = 0}},
        peaceful_mode = true,
        no_enemies_mode = true,
        property_expression_names = {},
        cliff_settings = {},
        territory_settings = {},
    }

    surface = game.create_surface(surface_name, settings)
    surface.generate_with_lab_tiles = true

    for _,force in pairs(game.forces) do
        force.set_surface_hidden(surface, true)
    end

    return surface
end

--- @param data HiddenCompositeData
--- @param composite CompositeEntity
--- @param id uint32
--- @param entity_data table
local function create_entity(data, composite, id, entity_data)
    entity_data = table.deep_copy(entity_data)

    entity_data.position = position.ensure_explicit(entity_data.position or {0, 0})
    entity_data.position = position.add(entity_data.position, {id * data.width, data.offset})

    local surface = get_surface()
    local entity = surface.create_entity(entity_data)
    if not entity then
        error('Failed to create entity ' .. entity_data.name)
    end
    composite_entities.add(composite, entity)
    return entity
end

local hidden_composite = {}

--- @param name string
--- @param width integer
--- @param height integer
--- @return HiddenCompositeFunctions
function hidden_composite.initialize(name, width, height)
    log(('Initializing hidden %s: %ix%i'):format(name, width, height))

    --- @type HiddenCompositeData?
    local data
    local main = get_main_storage()
    if main[name] then
        data = main[name]
        if data.width ~= width or data.height ~= height then
            error('Hidden composite group already initialized with different size: ' .. name)
        end
    else
        local step = math.ceiled(height + 8, 32)
        local offset = main.offset and (main.offset + step) or 0
        main.offset = offset

        data = get_storage(name)
        data.offset = offset
        data.width = width
        data.height = height
    end
    
    return {
        new_id = function() return new_id(data) end,
        release_id = function(id) release_id(data, id) end,
        get_surface = function() return get_surface() end,
        create_entity = function(composite, id, entity_data) return create_entity(data, composite, id, entity_data) end,
    }
end

--- @param event EventData.on_force_created
function hidden_composite.on_force_created(event)
    local force = event.force
    if not force then
        return
    end

    local surface = game.surfaces[surface_name]
    if not surface then
        return
    end

    force.set_surface_hidden(surface, true)
end

return hidden_composite
