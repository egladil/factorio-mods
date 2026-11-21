
local name = 'egladil-robo-hub'
local hidden = hidden_composite.initialize(name, 8, 8)

local function get_data()
    local data = storage[name]
    if not data then
        data = {}
        storage[name] = data
    end

    return data
end

event_manager.register({
    defines.events.on_built_entity,
    defines.events.on_entity_cloned,
    defines.events.on_robot_built_entity,
    defines.events.on_space_platform_built_entity,
    defines.events.on_trigger_created_entity,
    defines.events.script_raised_built,
    defines.events.script_raised_revive,
}, name .. '-on-add', function(event) --- @param event AddedEvent
    local entity = event.entity or event.created_entity or event.destination
    if not entity or not entity.valid then
        return
    end

    if entity.name ~= name then
        return
    end

    local data = get_data()

    local composite = composite_entities.create(entity)

    local roboport = entity.surface.create_entity{
        name = name .. '-roboport',
        position = {0, 0},
        force = entity.force,
    }
    if not roboport then
        error('Failed to create entity')
    end

    composite_entities.add(composite, roboport)

    local hidden_id = hidden.new_id()
    data[entity.unit_number] = hidden_id

    local hub_proxy = hidden.create_entity(composite, hidden_id, {
        name = 'egladil-proxy-container',
        position = {0, 0},
        force = entity.force,
    })
    hub_proxy.proxy_target_entity = entity
    hub_proxy.proxy_target_inventory = defines.inventory.hub_main

    local robo_proxy = hidden.create_entity(composite, hidden_id, {
        name = 'egladil-proxy-container',
        position = {2, 0},
        force = entity.force,
    })
    robo_proxy.proxy_target_entity = roboport
    robo_proxy.proxy_target_inventory = defines.inventory.roboport_robot

    local add_inserter = hidden.create_entity(composite, hidden_id, {
        name = 'egladil-void-bulk-inserter',
        position = {1, 0},
        direction = defines.direction.west,
        force = entity.force,
    })
    add_inserter.set_filter(1, 'logistic-robot')
    add_inserter.inserter_stack_size_override = 10

    local remove_inserter = hidden.create_entity(composite, hidden_id, {
        name = 'egladil-void-bulk-inserter',
        position = {1, 0},
        direction = defines.direction.east,
        force = entity.force,
    })
    remove_inserter.inserter_stack_size_override = 10
    
    local robo_red = robo_proxy.get_wire_connector(defines.wire_connector_id.circuit_red, true) --[[@as LuaWireConnector]]
    local add_red = add_inserter.get_wire_connector(defines.wire_connector_id.circuit_red, true) --[[@as LuaWireConnector]]
    local remove_red = remove_inserter.get_wire_connector(defines.wire_connector_id.circuit_red, true) --[[@as LuaWireConnector]]
    robo_red.connect_to(add_red, false, defines.wire_origin.script)
    robo_red.connect_to(remove_red, false, defines.wire_origin.script)

    local add_control = add_inserter.get_or_create_control_behavior() --[[@as LuaInserterControlBehavior]]
    local remove_control = remove_inserter.get_or_create_control_behavior() --[[@as LuaInserterControlBehavior]]

    add_control.circuit_enable_disable = true
    add_control.circuit_condition = signal_utils.condition({type='item', name='logistic-robot', quality='normal'}, '<', 50)
    
    remove_control.circuit_enable_disable = true
    remove_control.circuit_condition = signal_utils.condition({type='item', name='logistic-robot', quality='normal'}, '>', 100)
end)

event_manager.register({
    defines.events.on_player_mined_entity,
    defines.events.on_robot_mined_entity,
    defines.events.on_space_platform_mined_entity,
    defines.events.on_entity_died,
    defines.events.script_raised_destroy,
}, name .. '-on-remove', function(event) --- @param event RemovedEvent
    local entity = event.entity
    if not entity or not entity.valid then
        return
    end
    
    if entity.name ~= name then
        return
    end

    local composite = composite_entities.get_for_entity(entity)
    if not composite then
        return
    end

    composite_entities.remove(composite, entity)
    composite_entities.destroy(composite)

    local data = get_data()
    local hidden_id = data[entity.unit_number]
    data[entity.unit_number] = nil
    if hidden_id then
        hidden.release_id(hidden_id)
    end
end)
