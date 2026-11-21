
local name = 'egladil-inventory-sensor'
local hidden = hidden_composite.initialize(name, 4, 128)

--- @class InventorySensorFluidboxCache
--- @field entity LuaEntity
--- @field recipe string?
--- @field amount flib.Array<integer>
--- @field temperature flib.Array<integer>
--- @field other_amount flib.Array<integer>
--- @field other_temperature flib.Array<integer>

--- @class InventorySensorConfig
--- @field hidden_id uint32
--- @field needs_update boolean?
--- @field retarget_on_update boolean?
--- @field target_entity LuaEntity?
--- @field inventory_proxies table<defines.inventory, LuaEntity>
--- @field fluidbox_amount table<string, boolean>
--- @field fluidbox_temperature table<string, boolean>
--- @field fluidbox_cache InventorySensorFluidboxCache?
--- @field energy_signal SignalID?
--- @field heat_signal SignalID?

--- @class SerializedInventorySensorConfig
--- @field retarget_on_update boolean?
--- @field inventories flib.Array<defines.inventory>
--- @field fluidbox_amount flib.Array<string>
--- @field fluidbox_temperature flib.Array<string>
--- @field energy_signal SignalID?
--- @field heat_signal SignalID?

--- @param entity LuaEntity
--- @param composite CompositeEntity
--- @param config InventorySensorConfig
--- @param index defines.inventory
local function create_proxy(entity, composite, config, index)
    local proxy = hidden.create_entity(composite, config.hidden_id, {
        name = 'egladil-proxy-container',
        position = {0, index},
        force = entity.force,
    })

    config.inventory_proxies[index] = proxy

    return proxy
end

--- @param entity LuaEntity
--- @param composite CompositeEntity
--- @param config InventorySensorConfig
--- @param inventory LuaInventory
local function connect_inventory(entity, composite, config, inventory)
    local target = config.target_entity
    if not target or not target.valid then
        target = inventory.entity_owner
        if not target then
            error('No target entity')
            return
        end
    elseif target ~= inventory.entity_owner then
        error('Inventory does not belong to target')
        return
    end

    local combinator_red = entity.get_wire_connector(defines.wire_connector_id.circuit_red, true) --[[@as LuaWireConnector]]
    local combinator_green = entity.get_wire_connector(defines.wire_connector_id.circuit_green, true) --[[@as LuaWireConnector]]

    log(('Connecting to %s:%s'):format(target.name, inventory.name or tostring(inventory.index)))
    local proxy = create_proxy(entity, composite, config, inventory.index)
    proxy.proxy_target_entity = target
    proxy.proxy_target_inventory = inventory.index

    local proxy_red = proxy.get_wire_connector(defines.wire_connector_id.circuit_red, true) --[[@as LuaWireConnector]]
    local proxy_green = proxy.get_wire_connector(defines.wire_connector_id.circuit_green, true) --[[@as LuaWireConnector]]

    proxy_red.connect_to(combinator_red, false, defines.wire_origin.script)
    proxy_green.connect_to(combinator_green, false, defines.wire_origin.script)

    config.target_entity = target
end

--- @param entity LuaEntity
--- @param composite CompositeEntity
--- @param config InventorySensorConfig
--- @param index defines.inventory
local function disconnect_inventory(entity, composite, config, index)
    local target = config.target_entity
    if not target or not target.valid then
        return
    end

    local proxy = config.inventory_proxies[index]
    if not proxy then
        return
    end

    log(('Disonnecting from %s:%i'):format(target.name, index))
    composite_entities.remove(composite, proxy)
    proxy.destroy()
    config.inventory_proxies[index] = nil
end

--- @param entity LuaEntity
--- @param composite CompositeEntity
--- @param config InventorySensorConfig
local function reconnect_inventories(entity, composite, config)
    local target = config.target_entity
    if not target or not target.valid then
        return
    end

    --- @type flib.Array<defines.inventory>
    local to_remove = {}
    for i,proxy in pairs(config.inventory_proxies) do
        local inventory = target.get_inventory(i)
        if inventory then
            proxy.proxy_target_entity = target
            proxy.proxy_target_inventory = i
        else
            table.insert(to_remove, i)
        end
    end

    for _,i in pairs(to_remove) do
        disconnect_inventory(entity, composite, config, i)
    end
end

--- @param entity  LuaEntity
local function has_energy_buffer(entity)
    if entity.prototype.electric_energy_source_prototype and entity.electric_buffer_size and entity.electric_buffer_size > 0 then
        return true
    else
        return false
    end
end

--- @param entity  LuaEntity
local function has_heat_buffer(entity)
    local prototype = entity.prototype
    if prototype.heat_buffer_prototype or prototype.heat_energy_source_prototype then
        return true
    else
        return false
    end
end

--- @param entity LuaEntity
--- @return integer
local function count_fluidboxes(entity)
    local count = 0
    for i = 1, entity.fluids_count do
        if entity.get_fluid_box_prototype(i) then
            count = i
        end
    end
    return count
end

--- @param entity LuaEntity
--- @return LuaEntity?
local function find_target(entity)
    local target_pos = position.add(entity.position, position.from_direction(entity.direction, 1))

    local entities = entity.surface.find_entities({target_pos, target_pos})

    for _, target in pairs(entities) do
        for i = 1, target.get_max_inventory_index() do
            local inventory = target.get_inventory(i)
            if inventory then
                return target
            end
        end
    end

    for _, target in pairs(entities) do
        if #target.prototype.fluidbox_prototypes > 0 or target.fluids_count > 0 then
            return target
        end
    end

    for _, target in pairs(entities) do
        if has_heat_buffer(target) then
            return target
        end
    end

    for _, target in pairs(entities) do
        if has_energy_buffer(target) then
            return target
        end
    end
end

--- @param entity LuaEntity
--- @param composite CompositeEntity
--- @param config InventorySensorConfig
--- @return LuaEntity?
local function reconnect_or_retarget(entity, composite, config)
    local target = config.target_entity
    if not target or not target.valid then
        target = find_target(entity)
        config.target_entity = target
    end

    if target and target.valid then
        reconnect_inventories(entity, composite, config)
        return target
    end
end

--- @param entity LuaEntity?
local function on_added(entity)
    if not entity or not entity.valid then
        return
    end

    local composite = composite_entities.create(entity)

    local config = configuration.get(entity) --[[@as InventorySensorConfig]]
    config.hidden_id = hidden.new_id()
    config.inventory_proxies = {}
    config.fluidbox_amount = {}
    config.fluidbox_temperature = {}

    entity.rotatable = false

    local target = find_target(entity)
    if target then
        config.target_entity = target
    end
end

--- @param entity LuaEntity?
local function on_removed(entity)
    if not entity or not entity.valid then
        return
    end

    local composite = composite_entities.get_for_entity(entity)
    if not composite then
        return
    end

    local config = configuration.get(entity) --[[@as InventorySensorConfig]]

    composite_entities.remove(composite, entity)
    composite_entities.destroy(composite)

    if config then
        hidden.release_id(config.hidden_id)
    end

    configuration.remove(entity)
end

--- @param entity LuaEntity
local function is_crafting_machine(entity)
    local type = entity.type
    return type == 'assembling-machine' or type == 'furnace' or type == 'rocket-silo'
end

--- @param config InventorySensorConfig
local function check_fluidbox_cache(config)
    local target = config.target_entity
    if not target then
        config.fluidbox_cache = nil
        return
    end

    local recipe = is_crafting_machine(target) and target.get_recipe() or nil
    local recipe_name = recipe and recipe.name or nil

    local cache = config.fluidbox_cache
    if cache and cache.entity == target and cache.recipe == recipe_name then
        return
    end

    cache = {
        entity = target,
        recipe = recipe_name,
        amount = {},
        temperature = {},
        other_amount = {},
        other_temperature = {},
    }

    local fluidbox_count = count_fluidboxes(target)
    for i = 1, fluidbox_count do
        local prototypes = target.get_fluid_box_prototype(i)
        if prototypes then
            prototypes = prototypes.object_name and {prototypes} or prototypes

            local amount = false
            local temperature = false
            for _,prototype in pairs(prototypes) do
                local production_type = prototype.production_type
                if not amount and config.fluidbox_amount[production_type] then
                    amount = true
                end
                if not temperature and config.fluidbox_temperature[production_type] then
                    temperature = true
                end
                if amount and temperature then
                    break
                end
            end

            if amount then
                table.insert(cache.amount, i)
            end
            if temperature then
                table.insert(cache.temperature, i)
            end
        end
    end

    if config.fluidbox_amount['other'] then
        for i = fluidbox_count + 1, target.fluids_count do
            table.insert(cache.other_amount, i)
        end
    end
    if config.fluidbox_temperature['other'] then
        for i = fluidbox_count + 1, target.fluids_count do
            table.insert(cache.other_temperature, i)
        end
    end

    config.fluidbox_cache = cache
end

--- @param entity LuaEntity
--- @param composite CompositeEntity
--- @param config InventorySensorConfig
local function update_signals(entity, composite, config)
    local target = config.target_entity
    if not target or not target.valid then
        signal_utils.clear_control_section(entity)
        return
    end

    local control = signal_utils.recreate_control_section(entity)
    if not control then
        return
    end

    check_fluidbox_cache(config)

    --- @type table<string,number>
    local fluid_values = {}

    local fluidbox_cache = config.fluidbox_cache
    if fluidbox_cache then
        for _, i in pairs(fluidbox_cache.amount) do
            local fluidbox = target.get_fluid(i)
            if fluidbox and fluidbox.amount > 0 then
                local fluid_name = fluidbox.name
                local value = fluid_values[fluid_name] or 0
                fluid_values[fluid_name] = value + fluidbox.amount
            end
        end
        for _, i in pairs(fluidbox_cache.temperature) do
            local fluidbox = target.get_fluid(i)
            if fluidbox and fluidbox.amount > 0 then
                local fluid_name = fluidbox.name
                local value = fluid_values[fluid_name] or 0
                fluid_values[fluid_name] = value + fluidbox.temperature
            end
        end
        for _, i in pairs(fluidbox_cache.other_amount) do
            local fluid = target.get_fluid(i)
            if fluid and fluid.amount > 0 then
                local fluid_name = fluid.name
                local value = fluid_values[fluid_name] or 0
                fluid_values[fluid_name] = value + fluid.amount
            end
        end
        for _, i in pairs(fluidbox_cache.other_temperature) do
            local fluid = target.get_fluid(i)
            if fluid and fluid.amount > 0 then
                local fluid_name = fluid.name
                local value = fluid_values[fluid_name] or 0
                fluid_values[fluid_name] = value + fluid.temperature
            end
        end
    end

    --- @type LogisticFilter[]
    local signals = {}
    for fluid_name, value in pairs(fluid_values) do
        table.insert(signals, {value = {type = 'fluid', name = fluid_name}, min = math.round(value)})
    end

    if config.energy_signal and has_energy_buffer(target) then
        table.insert(signals, {
            value = config.energy_signal,
            min = math.round(100 * target.energy / target.electric_buffer_size),
        })
    end
    if config.heat_signal and has_heat_buffer(target) then
        table.insert(signals, {
            value = config.heat_signal,
            min = math.round(target.temperature),
        })
    end

    signal_utils.update_signals(control, signals)
end

--- @param entity LuaEntity?
local function on_update(entity)
    if not entity or not entity.valid then
        return
    end

    local config = configuration.get(entity) --[[@as InventorySensorConfig]]
    if not config then
        return
    end

    if not config.needs_update then
        return
    end

    local composite = composite_entities.get_for_entity(entity)
    if not composite then
        return
    end

    if config.retarget_on_update then
        local target = find_target(entity)
        if target ~= config.target_entity then
            config.target_entity = target
            reconnect_inventories(entity, composite, config)
        end
    end

    update_signals(entity, composite, config)
end

--- @param window LuaGuiElement
--- @param entity LuaEntity
local function rebuild_gui_content(window, entity)
    local frame = gui_utils.get_or_create_main_frame(window)

    frame.clear()

    local composite = composite_entities.get_for_entity(entity)
    if not composite then
        return
    end

    local config = configuration.get(entity) --[[@as InventorySensorConfig]]
    if not config then
        return
    end

    local target = config.target_entity
    if not target or not target.valid then
        target = reconnect_or_retarget(entity, composite, config)
    end

    local preview_table = frame.add({type = 'table', column_count = 2})
    gui_utils.add_entity_preview(preview_table, entity)
    gui_utils.add_entity_preview(preview_table, target)

    if not target then
        return
    end

    local any_inventory = false
    for i = 1, target.get_max_inventory_index() do
        local inventory = target.get_inventory(i)
        if inventory then
            frame.add({
                type = 'checkbox',
                name = ('inv-%i'):format(inventory.index),
                caption = inventory.name and {('egladil-interface.inventory-%s'):format(inventory.name)} or tostring(inventory.index),
                state = config.inventory_proxies[inventory.index] and true or false,
            })
            any_inventory = true
        end
    end

    if any_inventory then
        frame.add({type = 'line'})
    end

    local possible_fluidboxes = {}
    local any_fluidbox = false
    for _, prototype in pairs(target.prototype.fluidbox_prototypes) do
        possible_fluidboxes[prototype.production_type] = true
        any_fluidbox = true
    end

    local table = frame.add({type='table', column_count=3})

    for _,production_type in pairs({'none', 'input', 'input-output', 'output'}) do
        if possible_fluidboxes[production_type] then
            table.add({
                type='label',
                caption = {('egladil-interface.fluidbox-%s'):format(production_type)},
                tooltip = {'egladil-interface.update-cost-tooltip'},
            })
            table.add({type='label', caption='  '})
            table.add({
                type = 'switch',
                name = ('fb-%s'):format(production_type),
                allow_none_state = true,
                left_label_caption = {'egladil-interface.fluidbox-amount'},
                right_label_caption = {'egladil-interface.fluidbox-temperature'},
                switch_state = (config.fluidbox_amount[production_type] and 'left') or (config.fluidbox_temperature[production_type] and 'right') or 'none',
            })
        end
    end

    if target.fluids_count > count_fluidboxes(target) then
        table.add({
            type='label',
            caption = {('egladil-interface.fluidbox-other'):format(production_type)},
            tooltip = {'egladil-interface.update-cost-tooltip'},
        })
        table.add({type='label', caption='  '})
        table.add({
            type = 'switch',
            name = 'fb-other',
            allow_none_state = true,
            left_label_caption = {'egladil-interface.fluidbox-amount'},
            right_label_caption = {'egladil-interface.fluidbox-temperature'},
            switch_state = (config.fluidbox_amount['other'] and 'left') or (config.fluidbox_temperature['other'] and 'right') or 'none',
        })
        any_fluidbox = true
    end

    if any_fluidbox then
        frame.add({type = 'line'})
    end

    local any_buffer = false
    if has_energy_buffer(target) then
        any_buffer = true
        table = frame.add({type='table', column_count=2})
        table.add({
            type = 'choose-elem-button',
            name = 'energy-signal',
            elem_type = 'signal',
            signal = config.energy_signal,
        })
        table.add({
            type='label',
            caption = {'egladil-interface.energy-buffer'},
            tooltip = {'egladil-interface.update-cost-tooltip'},
        })
    end
    if has_heat_buffer(target) then
        any_buffer = true
        table = frame.add({type='table', column_count=2})
        table.add({
            type = 'choose-elem-button',
            name = 'heat-signal',
            elem_type = 'signal',
            signal = config.heat_signal,
        })
        table.add({
            type='label',
            caption = {'egladil-interface.heat-buffer'},
            tooltip = {'egladil-interface.update-cost-tooltip'},
        })
    end

    if any_buffer then
        frame.add({type = 'line'})
    end

    frame.add({
        type = 'checkbox',
        name = 'retarget',
        caption = {'egladil-interface.retarget-on-update'},
        tooltip = {'egladil-interface.update-cost-tooltip'},
        state = config.retarget_on_update and true or false,
    })

    frame.add({type = 'line'})
    gui_utils.add_signals_previews(frame, 'signals-preview', entity, 'output')
end

--- @param player LuaPlayer
--- @param entity LuaEntity
--- @param window LuaGuiElement
local function on_window_opened(player, entity, window)
    rebuild_gui_content(window, entity)
end

--- @param player LuaPlayer
--- @param entity LuaEntity
--- @param window LuaGuiElement
local function update_window(player, entity, window)
    if not entity or not entity.valid then
        return
    end

    local signals = gui_utils.find_by_name(window, 'signals-preview')
    if not signals then
        return
    end

    gui_utils.update_signals_previews(signals, entity)
end

--- @param config InventorySensorConfig
local function calc_needs_update(config)
    local needs_update = config.retarget_on_update or
        (config.energy_signal and true) or
        (config.heat_signal and true)

    if not needs_update then
        for _, value in pairs(config.fluidbox_amount) do
            if value then
                needs_update = true
                break
            end
        end
    end

    if not needs_update then
        for _, value in pairs(config.fluidbox_temperature) do
            if value then
                needs_update = true
                break
            end
        end
    end

    config.needs_update = needs_update
end

event_manager.register({
    defines.events.on_gui_click,
}, name, function(event) --- @param event EventData.on_gui_click
    local element = event.element
    if not element or not element.valid then
        return
    end

    local player = game.players[event.player_index]
    if not player then
        return
    end

    local window = gui_utils.find_parent_frame(element, name)
    if not window then
        return
    end

    if element.name == 'close' then
        window.destroy()
        return
    end

    local entity = get_player_data(player).selected_entity
    if not entity then
        return
    end

    local composite = composite_entities.get_for_entity(entity)
    if not composite then
        return
    end

    local config = configuration.get(entity) --[[@as InventorySensorConfig]]
    if not config then
        return
    end

    local target = config.target_entity
    if not target or not target.valid then
        return
    end

    local refresh = false
    if element.name == 'retarget' then
        config.retarget_on_update = (not config.retarget_on_update) and true or nil
        refresh = true
    elseif element.name:sub(1, 4) == 'inv-' then
        local index = tonumber(element.name:sub(5)) --[[@as defines.inventory?]]
        if index then
            if config.inventory_proxies[index] then
                disconnect_inventory(entity, composite, config, index)
            else
                local inventory = target.get_inventory(index)
                if inventory then
                    connect_inventory(entity, composite, config, inventory)
                end
            end
            refresh = true
        end
    end

    if refresh then
        calc_needs_update(config)
        update_signals(entity, composite, config)
        rebuild_gui_content(window, entity)
    end
end)

event_manager.register({
    defines.events.on_gui_elem_changed,
    defines.events.on_gui_switch_state_changed,
}, name, function(event) --- @param event EventData.on_gui_elem_changed|EventData.on_gui_switch_state_changed
    local element = event.element
    if not element or not element.valid then
        return
    end

    local player = game.players[event.player_index]
    if not player then
        return
    end

    local window = gui_utils.find_parent_frame(element, name)
    if not window then
        return
    end

    local entity = get_player_data(player).selected_entity
    if not entity then
        return
    end

    local composite = composite_entities.get_for_entity(entity)
    if not composite then
        return
    end

    local config = configuration.get(entity) --[[@as InventorySensorConfig]]
    if not config then
        return
    end

    local target = config.target_entity
    if not target or not target.valid then
        return
    end

    local refresh = false
    if element.name == 'energy-signal' then
        config.energy_signal = (element.elem_type == 'signal') and element.elem_value or nil --[[@as SignalID?]]
        refresh = true
    elseif element.name == 'heat-signal' then
        config.heat_signal = (element.elem_type == 'signal') and element.elem_value or nil --[[@as SignalID?]]
        refresh = true
    elseif element.name:sub(1, 3) == 'fb-' then
        local production_type = element.name:sub(4)
        if element.switch_state == 'left' then
            config.fluidbox_amount[production_type] = true
            config.fluidbox_temperature[production_type] = nil
        elseif element.switch_state == 'right' then
            config.fluidbox_amount[production_type] = nil
            config.fluidbox_temperature[production_type] = true
        else
            config.fluidbox_amount[production_type] = nil
            config.fluidbox_temperature[production_type] = nil
        end
        config.fluidbox_cache = nil
        refresh = true
    end

    if refresh then
        calc_needs_update(config)
        update_signals(entity, composite, config)
        rebuild_gui_content(window, entity)
    end
end)

--- @param entity LuaEntity
--- @return SerializedInventorySensorConfig?
local function serialize_config(entity)
    local config = configuration.get(entity) --[[@as InventorySensorConfig]]
    if not config then
        return nil
    end

    --- @type SerializedInventorySensorConfig
    local serialized = {
        retarget_on_update=config.retarget_on_update or nil,
        inventories={},
        fluidbox_amount={},
        fluidbox_temperature={},
        energy_signal=config.energy_signal and table.deep_copy(config.energy_signal),
        heat_signal=config.heat_signal and table.deep_copy(config.heat_signal)
    }

    for i,_ in pairs(config.inventory_proxies) do
        table.insert(serialized.inventories, i)
    end

    for k,_ in pairs(config.fluidbox_amount) do
        table.insert(serialized.fluidbox_amount, k)
    end

    for k,_ in pairs(config.fluidbox_temperature) do
        table.insert(serialized.fluidbox_temperature, k)
    end

    return serialized
end

--- @param entity LuaEntity
--- @param serialized SerializedInventorySensorConfig
local function apply_config(entity, serialized)
    local composite = composite_entities.get_for_entity(entity)
    if not composite then
        return
    end

    local config = configuration.get(entity) --[[@as InventorySensorConfig]]
    if not config then
        return
    end

    local target = config.target_entity
    if not target or not target.valid then
        target = find_target(entity)
        config.target_entity = target
    end


    config.retarget_on_update = serialized.retarget_on_update or nil
    config.energy_signal = serialized.energy_signal and table.deep_copy(serialized.energy_signal)
    config.heat_signal = serialized.heat_signal and table.deep_copy(serialized.heat_signal)

    local existing = {}
    for i,_ in pairs(config.inventory_proxies) do
        existing[i] = true
    end

    for _,i in pairs(serialized.inventories) do
        if existing[i] then
            existing[i] = nil
        else
            local inventory = target and target.get_inventory(i)
            if inventory then
                connect_inventory(entity, composite, config, inventory)
            end
        end
    end

    for i,_ in pairs(existing) do
        disconnect_inventory(entity, composite, config, i)
    end

    reconnect_inventories(entity, composite, config)

    config.fluidbox_amount = {}
    for _,k in pairs(serialized.fluidbox_amount) do
        config.fluidbox_amount[k] = true
    end

    config.fluidbox_temperature = {}
    for _,k in pairs(serialized.fluidbox_temperature) do
        config.fluidbox_temperature[k] = true
    end

    config.fluidbox_cache = nil

    calc_needs_update(config)
    update_signals(entity, composite, config)
end

--- @param entity LuaEntity
--- @param source LuaEntity
local function copy_other(entity, source)
    local composite = composite_entities.get_for_entity(entity)
    if not composite then
        return
    end

    local config = configuration.get(entity) --[[@as InventorySensorConfig]]
    if not config then
        return
    end

    update_signals(entity, composite, config)
end

--- @param entity LuaEntity
--- @param constructed LuaEntity
local function adjacent_construction(entity, constructed)
    local composite = composite_entities.get_for_entity(entity)
    if not composite then
        return
    end

    local config = configuration.get(entity) --[[@as InventorySensorConfig]]
    if not config then
        return
    end

    reconnect_or_retarget(entity, composite, config)
end

---@type CombinatorInfo
return {
    name = name,
    on_added=function(event, entity) on_added(entity) end,
    on_removed=function(event, entity) on_removed(entity) end,
    update=on_update,
    serialize_config=serialize_config,
    apply_config=apply_config,
    copy_other=copy_other,
    adjacent_construction=adjacent_construction,
    on_window_opened=on_window_opened,
    update_window=update_window,
}
