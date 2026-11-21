local table = require('__egladil-lib__.lib.table')
local position = require('__flib__.position')
local math = require('__egladil-lib__.lib.math')
local composite_entities = require('__egladil-lib__.lib.composite_entities')

local surface_name = 'egladil-hidden-composites'

--- @class HiddenCompositeFunctions
--- @field new_id fun(): uint32
--- @field release_id fun(uint32)
--- @field get_surface fun(): LuaSurface
--- @field create_entity fun(composite: CompositeEntity, id: uint32, entity_data: table): LuaEntity
--- @field create_entities fun(composite: CompositeEntity, id: uint32, blueprint_data: table): flib.Array<LuaEntity>
--- @field destroy_entity fun(composite: CompositeEntity, id: uint32, entity: LuaEntity)

--- @class HiddenCompositeData
--- @field offset integer
--- @field width integer
--- @field height integer
--- @field next_id uint32
--- @field free_ids flib.Array<uint32>

--- @class HiddenCompositeParams
--- @field name string
--- @field width integer
--- @field height integer

--- @class HiddenCompositeDataWrapper
--- @field data HiddenCompositeData?
--- @field params HiddenCompositeParams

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
--- @param id uint32
local function calc_offset(data, id)
    return {x = id * data.width, y = data.offset}
end

--- @param data HiddenCompositeData
--- @param id uint32
--- @param setup_data table
local function prepare_data(data, id, setup_data)
    setup_data = table.deep_copy(setup_data)

    setup_data.position = position.ensure_explicit(setup_data.position or {0, 0})
    setup_data.position = position.add(setup_data.position, calc_offset(data, id))

    return setup_data
end

--- @param data HiddenCompositeData
--- @param composite CompositeEntity
--- @param id uint32
--- @param entity_data table
local function create_entity(data, composite, id, entity_data)
    entity_data = prepare_data(data, id, entity_data)

    local surface = get_surface()
    local entity = surface.create_entity(entity_data)
    if not entity then
        error('Failed to create entity ' .. entity_data.name)
    end
    composite_entities.add(composite, entity)
    return entity
end

--- @param data HiddenCompositeData
--- @param composite CompositeEntity
--- @param id uint32
--- @param blueprint_data table
local function create_entities(data, composite, id, blueprint_data)
    blueprint_data = prepare_data(data, id, blueprint_data)

    local inventory = game.create_inventory(1)
    local blueprint = inventory.find_empty_stack()
    if blueprint.import_stack(blueprint_data.string) ~= 0 then
        error('Failed to import blueprint')
    end

    local surface = get_surface()
    surface.request_to_generate_chunks(blueprint_data.position, math.max(data.width, data.height) / 16)
    surface.force_generate_chunk_requests()

    local entities = blueprint.build_blueprint{
        surface = surface,
        build_mode = defines.build_mode.superforced,
        skip_fog_of_war = false,
        raise_built = false,

        force = blueprint_data.force,
        position = blueprint_data.position,
        direction = blueprint_data.direction,
        by_player = blueprint_data.by_player,
    }

    local new_entities = {}

    for _, ghost in pairs(entities) do
        local entity
        if ghost.type == 'entity-ghost' then
            local items, real_entity, item_request_proxy = ghost.silent_revive{raise_revive=false}
            entity = real_entity
        elseif ghost.type == 'tile-ghost' then
            ghost.destroy()
        else
            entity = ghost
        end

        if entity then
            table.insert(new_entities, entity)
            composite_entities.add(composite, entity)
        else
            log('Failed to revive ' .. ghost.ghost_type .. '.' .. ghost.ghost_name)
        end
    end

    inventory.destroy()

    return new_entities
end

--- @param data HiddenCompositeData
--- @param composite CompositeEntity
--- @param id uint32
--- @param entity LuaEntity
local function destroy_entity(data, composite, id, entity)
    composite_entities.remove(composite, entity)
    entity.destroy()
end

--- @param wrapper HiddenCompositeDataWrapper
local function lazy_initialization(wrapper)
    if wrapper.data then
        return
    end

    local name = wrapper.params.name
    local width = wrapper.params.width
    local height = wrapper.params.height

    log(('Lazy initializing hidden %s: %ix%i'):format(name, width, height))

    --- @type HiddenCompositeData?
    local data
    local main = get_main_storage()

    log(serpent.block(main))

    if main[name] then
        data = main[name]
        if data.width ~= width or data.height ~= height then
            error('Hidden composite group already initialized with different size: ' .. name)
        end
    else
        local step = math.ceiled(height + 8, 32)
        local offset = main.offset or 0
        main.offset = offset + step

        data = get_storage(name)
        data.offset = offset
        data.width = width
        data.height = height
    end

    wrapper.data = data
end

local hidden_composite = {}

--- @param name string
--- @param width integer
--- @param height integer
--- @return HiddenCompositeFunctions
function hidden_composite.initialize(name, width, height)
    log(('Registering hidden %s: %ix%i'):format(name, width, height))

    --- @type HiddenCompositeDataWrapper
    local wrapper = {
        params = {
            name = name,
            width = width,
            height = height,
        }
    }

    return {
        new_id = function()
            lazy_initialization(wrapper)
            return new_id(wrapper.data)
        end,
        release_id = function(id)
            lazy_initialization(wrapper)
            release_id(wrapper.data, id)
        end,
        get_surface = function() return get_surface() end,
        create_entity = function(composite, id, entity_data)
            lazy_initialization(wrapper)
            return create_entity(wrapper.data, composite, id, entity_data)
        end,
        create_entities = function(composite, id, blueprint_data)
            lazy_initialization(wrapper)
            return create_entities(wrapper.data, composite, id, blueprint_data)
        end,
        destroy_entity = function(composite, id, entity)
            lazy_initialization(wrapper)
            return destroy_entity(wrapper.data, composite, id, entity)
        end,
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
