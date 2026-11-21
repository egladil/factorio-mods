table = require('__egladil-lib__.lib.table')
position = require('__flib__.position')
bounding_box = require('__flib__.bounding-box')
meld = require('meld')

hash = require('__egladil-lib__.lib.hash')
color = require('__egladil-lib__.lib.color')
math = require('__egladil-lib__.lib.math')
order = require('__egladil-lib__.lib.order')
random = require('__egladil-lib__.lib.random')
event_manager = require('__egladil-lib__.lib.event_manager')
update_spreader = require('__egladil-lib__.lib.update_spreader')
composite_entities = require('__egladil-lib__.lib.composite_entities')
gui_utils = require('lib.gui-utils')
signal_utils = require('lib.signal-utils')
hidden_composite = require('lib.hidden-composite')
schedule_utils = require('lib.schedule')
blueprint_utils = require('lib.blueprint-utils')
configuration = require('lib.configuration')

local update_rate = 60
local rare_update_rate = 60 * 60
local gui_update_rate = 6
local blueprint_config_tag = 'egladil-combinators-config'

--- @alias AddedEvent
--- |EventData.on_built_entity
--- |EventData.on_entity_cloned
--- |EventData.on_robot_built_entity
--- |EventData.on_space_platform_built_entity
--- |EventData.script_raised_built
--- |EventData.script_raised_revive
---
--- @alias RemovedEvent
--- |EventData.on_player_mined_entity
--- |EventData.on_robot_mined_entity
--- |EventData.on_space_platform_mined_entity
--- |EventData.on_entity_died
--- |EventData.script_raised_destroy

--- @alias UpdateFunction fun(entity: LuaEntity?)
--- @alias AddedFunction fun(event: AddedEvent, entity: LuaEntity?)
--- @alias RemovedFunction fun(event: RemovedEvent, entity: LuaEntity?)
--- @alias SerializeConfigFunction fun(entity: LuaEntity): table?
--- @alias ApplyConfigFunction fun(entity: LuaEntity, serialized: table)
--- @alias CopyOtherFunction fun(entity: LuaEntity, source: LuaEntity)
--- @alias AdjacentConstructionFunction fun(entity: LuaEntity, constructed: LuaEntity)
--- @alias TickFunction fun()
--- @alias WindowOpenedFunction fun(player: LuaPlayer, entity: LuaEntity, window: LuaGuiElement)
--- @alias WindowUpdateFunction fun(player: LuaPlayer, entity: LuaEntity, window: LuaGuiElement)

--- @class CombinatorInfo
--- @field name string
--- @field update UpdateFunction?
--- @field rare_update UpdateFunction?
--- @field on_added AddedFunction?
--- @field on_removed RemovedFunction?
--- @field serialize_config SerializeConfigFunction?
--- @field apply_config ApplyConfigFunction?
--- @field copy_other CopyOtherFunction?
--- @field adjacent_construction AdjacentConstructionFunction?
--- @field on_tick TickFunction?
--- @field on_window_opened WindowOpenedFunction?
--- @field on_sidebar_opened WindowOpenedFunction?
--- @field update_window WindowUpdateFunction?

--- @class BlueprintData
--- @field source LuaEntity
--- @field config table?

--- @class GhostData
--- @field ghost LuaEntity
--- @field unit_number uint64
--- @field key string
--- @field tags table

--- @class GhostDataStorage
--- @field key_to_id table<string,uint64>
--- @field data table<uint64,GhostData>

--- @class PlayerData
--- @field player_index integer
--- @field selected_entity LuaEntity?
--- @field open_window LuaGuiElement?
--- @field blueprint table<string,BlueprintData>?

on_added_events = {
    defines.events.on_built_entity,
    defines.events.on_entity_cloned,
    defines.events.on_robot_built_entity,
    defines.events.on_space_platform_built_entity,
    defines.events.script_raised_built,
    defines.events.script_raised_revive,
}

on_removed_events = {
    defines.events.on_player_mined_entity,
    defines.events.on_robot_mined_entity,
    defines.events.on_space_platform_mined_entity,
    defines.events.on_entity_died,
    defines.events.script_raised_destroy,
}


---@type flib.Array<CombinatorInfo>
local combinator_list = {
    require('scripts.decider-combinator'),

    require('scripts.asteroid-combinator'),
    require('scripts.electric-network-sensor'),
    require('scripts.ghost-combinator'),
    require('scripts.inventory-sensor'),
    require('scripts.location-combinator'),
    require('scripts.platform-combinator'),
    require('scripts.property-combinator'),
    require('scripts.stack-combinator'),
    require('scripts.status-panel'),
}

--- @type table<string, CombinatorInfo>
local combinator_map = {}
--- @type flib.Array<string>
local combinator_names = {}
--- @type flib.Array<TickFunction>
local tick_functions = {}
for _,combinator in pairs(combinator_list) do
    if prototypes.entity[combinator.name] then
        combinator_map[combinator.name] = combinator
        table.insert(combinator_names, combinator.name)

        if combinator.on_tick then
            table.insert(tick_functions, combinator.on_tick)
        end
    end
end


--- @param player LuaPlayer
--- @return PlayerData
function get_player_data(player)
    local storage_name = 'player-data'
    local data = storage[storage_name] --[[@as table<integer,PlayerData>]]
    if not data then
        data = {}
        storage[storage_name] = data
    end


    local player_data = data[player.index]
    if not player_data then
        player_data = {
            player_index = player.index
        }
        data[player.index] = player_data
    end

    return player_data
end

--- @param entity LuaEntity|BlueprintEntity
local function is_ghost(entity)
    return entity.type == 'entity-ghost'
end

--- @param entity LuaEntity|BlueprintEntity
local function get_actual_name(entity)
    return is_ghost(entity) and entity.ghost_name or entity.name
end

--- @param entity LuaEntity|BlueprintEntity
local function get_blueprint_key(entity)
    local pos = position.ensure_explicit(entity.position)
    return ('%s:%i:%i'):format(get_actual_name(entity), pos.x, pos.y)
end

--- @param entity LuaEntity
local function get_entity_key(entity)
    local pos = position.ensure_explicit(entity.position)
    return ('%i:%s:%i:%i'):format(entity.surface_index, get_actual_name(entity), pos.x, pos.y)
end

local function get_ghost_data_storage()
    local storage_name = 'ghost-data'
    local data = storage[storage_name] --[[@as GhostDataStorage]]
    if not data then
        data = {
            key_to_id = {},
            data = {},
        }
        storage[storage_name] = data
    end

    return data
end

--- @param entity LuaEntity
--- @return GhostData?
local function get_ghost_data(entity)
    local data = get_ghost_data_storage()

    local ghost_data = data.data[entity.unit_number]
    if ghost_data then
        log(('found ghost data: %i'):format(entity.unit_number))
        return ghost_data
    end

    local key = get_entity_key(entity)
    local id = data.key_to_id[key]
    if id then
        ghost_data = data.data[id]
        if ghost_data then
            log(('found ghost data: %i, %s'):format(id, key))
            return ghost_data
        else
            data.data[id] = nil
        end
    end

    if is_ghost(entity) then
        id = entity.unit_number

        log(('create ghost data: %i, %s'):format(id, key))

        ghost_data = {
            ghost = entity,
            unit_number = id,
            key = key,
            tags = entity.tags or {},
        }
        data.key_to_id[key] = id
        data.data[id] = ghost_data
        return ghost_data
    else
        log(('no ghost data: %s'):format(key))
        return nil
    end
end

--- @param unit_number uint64
function clear_ghost_data(unit_number)
    local data = get_ghost_data_storage()

    log(('clear ghost data: %i'):format(unit_number))

    local ghost_data = data.data[unit_number]
    if not ghost_data then
        return
    end

    data.data[unit_number] = nil
    data.key_to_id[ghost_data.key] = nil
end

--- @param combinator CombinatorInfo
--- @param source LuaEntity
--- @param destination LuaEntity
local function copy_config(combinator, source, destination)
    if not combinator.serialize_config or not combinator.apply_config then
        return
    end

    local config = combinator.serialize_config(source)
    if config then
        combinator.apply_config(destination, config)
    end
end

local function register_spread_update(entity, combinator)
    if not entity or not entity.valid then
        return
    end

    if not combinator then
        combinator = combinator_map[entity.name]
        if not combinator then
            return
        end
    end

    local unit_number = entity.unit_number

    local combinator_update = combinator.update
    if combinator_update then
        update_spreader.register(update_rate, unit_number, function()
            combinator_update(entity)
            if not entity.valid then
                update_spreader.unregister(update_rate, unit_number)
            end
        end)
    end

    local rare_combinator_update = combinator.rare_update
    if rare_combinator_update then
        update_spreader.register(rare_update_rate, unit_number, function()
            rare_combinator_update(entity)
            if not entity.valid then
                update_spreader.unregister(rare_update_rate, unit_number)
            end
        end)
    end
end

event_manager.register(on_added_events, 'egladil-on-add-combinator', function(event) --- @param event AddedEvent
    local entity = event.entity or event.destination
    if not entity or not entity.valid then
        return
    end

    if is_ghost(entity) then
        local combinator = combinator_map[entity.ghost_name]
        if not combinator then
            return
        end

        if not get_ghost_data(entity) then
            error('Could not create ghost data for ghost entitiy')
        end
    else
        local combinator = combinator_map[entity.name]
        if combinator then
            if combinator.on_added then
                combinator.on_added(event, entity)
            end

            local update_combinator = combinator.update
            if update_combinator then
                update_combinator(entity)
            end
            local rare_update_combinator = combinator.update
            if rare_update_combinator then
                rare_update_combinator(entity)
            end
            if update_combinator or rare_update_combinator then
                register_spread_update(entity, combinator)
            end

            storage.combinators[entity.unit_number] = entity

            if event.name == defines.events.on_entity_cloned then
                copy_config(combinator, event.source, event.destination)
            else
                local ghost_data = get_ghost_data(entity)
                if ghost_data then
                    local config = ghost_data.tags[blueprint_config_tag] --[[@as table?]]
                    if config and combinator.apply_config then
                        combinator.apply_config(entity, config)
                    end
                    clear_ghost_data(ghost_data.unit_number)
                end
            end
        else
            local entities = entity.surface.find_entities_filtered{
                area = bounding_box.resize(entity.bounding_box, 1),
                name = combinator_names,
            }
            for _,neighbor in pairs(entities) do
                local combinator = combinator_map[neighbor.name]
                if combinator and combinator.adjacent_construction then
                    combinator.adjacent_construction(neighbor, entity)
                end
            end
        end
    end
end)

event_manager.register(on_removed_events, 'egladil-on-remove-combinator', function(event) --- @param event RemovedEvent
    local entity = event.entity
    if not entity or not entity.valid then
        return
    end

    if is_ghost(entity) then
        clear_ghost_data(entity.unit_number)
    else
        local combinator = combinator_map[entity.name]
        if not combinator then
            return
        end

        if combinator.on_removed then
            combinator.on_removed(event, entity)
        end

        if combinator.update then
            update_spreader.unregister(update_rate, entity.unit_number)
        end
        if combinator.rare_update then
            update_spreader.unregister(rare_update_rate, entity.unit_number)
        end

        storage.combinators[entity.unit_number] = nil
    end
end)

event_manager.register({
    defines.events.on_pre_ghost_deconstructed,
}, 'egladil-on-remove-combinator', function(event) --- @param event EventData.on_pre_ghost_deconstructed
    local entity = event.ghost
    if not entity or not entity.valid then
        return
    end

    clear_ghost_data(entity.unit_number)
end)

event_manager.register({
    defines.events.on_entity_settings_pasted,
}, 'egladil-on-combinator-settings-pasted', function(event) --- @param event EventData.on_entity_settings_pasted
    local source = event.source
    local destination = event.destination

    local combinator = combinator_map[destination.name]
    if not combinator then
        return
    end

    if source.name == destination.name then
        copy_config(combinator, source, destination)
    elseif combinator.copy_other then
        combinator.copy_other(destination, source)
    end

    if combinator.update then
        combinator.update(destination)
    end
end)

--- @param player LuaPlayer
--- @return LuaItemStack?
local function get_player_blueprint_stack(player)
    local stack = player.cursor_stack
    if stack and stack.valid_for_read and stack.name == 'blueprint' then
        return stack
    else
        return nil
    end
end

--- @param blueprint LuaRecord|LuaItemStack
--- @param blueprint_data table<string,BlueprintData>
local function store_blueprint_data(blueprint, blueprint_data)
    if not blueprint.is_blueprint_setup() then
        return
    end

    local entities = blueprint.get_blueprint_entities()
    if not entities then
        return
    end

    for index,entity in pairs(entities) do
        local key = get_blueprint_key(entity)
        local data = blueprint_data[key]
        if data and data.config then
            blueprint.set_blueprint_entity_tag(index, blueprint_config_tag, data.config)
        end
    end
end

event_manager.register({
    defines.events.on_player_setup_blueprint,
}, 'egladil-on-player-setup-blueprint', function(event) --- @param event EventData.on_player_setup_blueprint
    local player = game.players[event.player_index]
    if not player then
        return
    end

    local entities = event.mapping.get()
    if table_size(entities) < 1 then
        local surface = event.surface
        entities = surface.find_entities_filtered{
            area = event.area,
            force = player.force,
            name = combinator_names,
        }
    end

    --- @type table<string,BlueprintData>
    local blueprint_data = {}
    for _,entity in pairs(entities) do
        local combinator = combinator_map[entity.name]
        if combinator and combinator.serialize_config then
            local key = get_blueprint_key(entity)
            blueprint_data[key] = {
                source = entity,
                config = combinator.serialize_config(entity),
            }
        end
    end

    local blueprint = event.record or event.stack or get_player_blueprint_stack(player)
    if blueprint then
        store_blueprint_data(blueprint, blueprint_data)
    else
        get_player_data(player).blueprint = blueprint_data
    end
end)

event_manager.register({
    defines.events.on_player_configured_blueprint,
}, 'egladil-on-player-configured-blueprint', function(event) --- @param event EventData.on_player_configured_blueprint
    local player = game.players[event.player_index]
    if not player then
        return
    end

    local blueprint = get_player_blueprint_stack(player)
    if not blueprint then
        return
    end

    local player_data = get_player_data(player)
    if not player_data.blueprint then
        return
    end

    store_blueprint_data(blueprint, player_data.blueprint)
    player_data.blueprint = nil
end)


event_manager.register({
    defines.events.on_gui_opened,
}, 'egladil-on-gui-opened', function(event) --- @param event EventData.on_gui_opened
    local player = game.players[event.player_index]
    if not player then
        return
    end

    local data = get_player_data(player)

    if event.element and event.element.name == data.open_window then
        return
    end

    local entity = event.entity
    if not entity or not entity.valid then
        return
    end

    local combinator = combinator_map[entity.name]
    if not combinator then
        return
    end

    local on_window_opened = combinator.on_window_opened
    local on_sidebar_opened = combinator.on_sidebar_opened

    if on_window_opened then
        local window = gui_utils.create_entity_window(player, combinator.name)

        data.selected_entity = entity
        data.open_window = window

        on_window_opened(player, entity, window)

        player.opened = window
    elseif on_sidebar_opened then
        local window = gui_utils.create_entity_sidebar(player, entity.type, combinator.name)
        if window then
            data.selected_entity = entity
            data.open_window = window

            on_sidebar_opened(player, entity, window)
        end
    end
end)

event_manager.register({
        defines.events.on_gui_closed,
}, 'egladil-on-gui-closed', function(event) --- @param event EventData.on_gui_closed
    local player = game.players[event.player_index]
    if not player then
        return
    end

    local data = get_player_data(player)

    local open_window = data.open_window
    if not open_window or not open_window.valid then
        return
    end

    local element = event.element
    local entity = event.entity

    if element then
        if not element.valid or element ~= open_window then
            return
        end
    elseif entity then
        if entity ~= data.selected_entity or open_window.parent ~= player.gui.relative or entity.name ~= open_window.name then
            return
        end
    else
        return
    end

    data.selected_entity = nil
    data.open_window = nil

    if player.opened == element then
        player.opened = nil
    end

    open_window.destroy()
end)

event_manager.register({
    defines.events.on_gui_click,
}, 'egladil-on-gui-click', function(event) --- @param event EventData.on_gui_click
    local element = event.element
    if not element or not element.valid then
        return
    end

    if element.name ~= 'close' then
        return
    end

    local player = game.players[event.player_index]
    if not player then
        return
    end

    local data = get_player_data(player)

    local open_window = data.open_window
    if not open_window then
        return
    end

    local window = gui_utils.find_parent_frame(element, open_window.name)
    if window ~= open_window then
        return
    end

    data.open_window = nil
    data.selected_entity = nil

    open_window.destroy()
end)

--- @param player LuaPlayer
local function player_gui_update(player)
    local data = get_player_data(player)

    local open_window = data.open_window
    if not open_window or not open_window.valid then
        return
    end

    local combinator = combinator_map[open_window.name]
    if combinator and combinator.update_window then
        combinator.update_window(player, data.selected_entity, open_window)
    end
end

--- @param player_index uint32
local function register_player_gui_update(player_index)
    update_spreader.register(gui_update_rate, player_index, function()
        local player = game.players[player_index]
        if player and player.valid and player.connected then
            player_gui_update(player)
        else
            update_spreader.unregister(gui_update_rate, player_index)
        end
    end)
end

event_manager.register({
    defines.events.on_player_joined_game,
}, 'egladil-on-player-joined-game', function(event) --- @param event EventData.on_player_joined_game
    register_player_gui_update(event.player_index)
end)

event_manager.register({
    defines.events.on_player_left_game,
}, 'egladil-on-player-left-game', function(event) --- @param event EventData.on_player_left_game
    update_spreader.unregister(gui_update_rate, event.player_index)
end)

local function register_all_player_gui_updates()
    local data = storage['player-data']
    if not data then
        return
    end

    for _,player_data in pairs(data) do
        register_player_gui_update(player_data.player_index)
    end
end

local function update_all_combinators()
    if not storage.combinators then
        return
    end

    for _,entity in pairs(storage.combinators) do
        register_spread_update(entity)
    end
end

local function on_init()
    storage.combinators = {}

    for name, combinator in pairs(combinator_map) do
        for _, surface in pairs(game.surfaces) do
            local entities = surface.find_entities_filtered{ name = name }
            for _, entity in pairs(entities) do
                storage.combinators[entity.unit_number] = entity
            end
        end
    end

    update_all_combinators()
    register_all_player_gui_updates()
end

local on_configuration_changed = on_init

local function on_load()
    update_all_combinators()
    register_all_player_gui_updates()
end

local function on_tick()
    for _,tick_function in pairs(tick_functions) do
        tick_function()
    end

    update_spreader.on_tick()
end

script.on_init(on_init)
script.on_load(on_load)
script.on_configuration_changed(on_configuration_changed)
script.on_event(defines.events.on_tick, on_tick)
event_manager.register(defines.events.on_force_created, 'egladil-on-force-created', hidden_composite.on_force_created)

--- @param surface LuaSurface
--- @param target_surface LuaSurface?
--- @return LuaEntity[] pods matching the target
--- @return integer count all cargo pods on the surface
local function collect_pods(surface, target_surface)
    local count = surface.count_entities_filtered{type='cargo-pod'}
    if count == 0 then
        return {}, 0
    end

    local pods = {}
    for _, entity in pairs(surface.find_entities_filtered{type='cargo-pod'}) do
        local destination = entity.cargo_pod_destination
        if destination.station then
            if not target_surface or destination.station.surface == target_surface then
                table.insert(pods, entity)
            end
        end
    end

    return pods, count
end

--- @param entity LuaEntity
local function force_finish_pod(entity)
    local destination_inventory = entity.cargo_pod_destination.station.get_inventory(defines.inventory.hub_main)
    local pod_inventory = entity.get_inventory(defines.inventory.cargo_unit)
    game.print(' Pod ' .. entity.unit_number)
    if pod_inventory then
        for i=1,#pod_inventory do
            local stack = pod_inventory[i]
            if stack.count > 0 then
                game.print('  ' .. tostring(stack.count) .. ' ' .. stack.name)
                if destination_inventory then
                    local destination_stack = destination_inventory.find_empty_stack()
                    if destination_stack then
                        destination_stack.transfer_stack(stack)
                    end
                end
            end
        end

        if pod_inventory.is_empty() then
            game.print('  Destroying pod ' .. tostring(entity.unit_number))
            entity.destroy()
        end
    end
end

commands.add_command('force-finish-pods',
    'Transfer contents of all pods targeting current surface and then destroy them.',
    function(command)
        local player_surface
        if command.player_index then
            local player = game.get_player(command.player_index)
            if player then
                player_surface = player.surface
                game.print('Player is on ' .. player_surface.name)
            end
        end

        if not player_surface then
            return
        end

        for _,surface in pairs(game.surfaces) do
            local pods, count = collect_pods(surface, player_surface)

            if #pods > 0 then
                game.print(surface.name .. ': ' .. tostring(count) .. ' pods, ' .. tostring(#pods) .. ' targeting player surface')

                for _,entity in pairs(pods) do
                    force_finish_pod(entity)
                end
            end
        end
    end)

commands.add_command('force-finish-all-pods',
    'Transfer contents of all pods on all surfaces and then destroy them.',
    function(command)
        for _,surface in pairs(game.surfaces) do
            local pods, count = collect_pods(surface)

            if #pods > 0 then
                game.print(surface.name .. ': ' .. tostring(count) .. ' pods, ' .. tostring(#pods))

                for _,entity in pairs(pods) do
                    force_finish_pod(entity)
                end
            end
        end
    end)

commands.add_command('show-hidden-surfaces',
    'Show all hidden surfaces.',
    function(command)
        local player = command.player_index and game.get_player(command.player_index)
        if not player then
            return
        end

        local force = player.force
        if not force then
            return
        end

        for _,surface in pairs(game.surfaces) do
            force.set_surface_hidden(surface, false)
        end
    end)
