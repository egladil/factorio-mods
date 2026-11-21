
local name = 'egladil-platform-combinator'
local hidden = hidden_composite.initialize(name, 4, 8)

--- @type SignalID
local cache_signal = {type='virtual', name='signal-dot', quality='normal'}
--- @type DeciderCombinatorOutput
local cache_output = {signal = cache_signal, copy_count_from_input = false, constant = 1}

--- @class PlatformCombinatorConfig
--- @field hidden_id uint32
--- @field output_combinator LuaEntity
--- @field interrupt_input_combinator LuaEntity
--- @field interrupt_cache_combinator LuaEntity
--- @field interrupt_signal SignalID?
--- @field schedule_signal SignalID?
--- @field cant_leave_signal SignalID?

--- @class SerializedPlatformCombinatorConfig
--- @field interrupt_signal SignalID?
--- @field schedule_signal SignalID?
--- @field cant_leave_signal SignalID?

--- @param entity LuaEntity
--- @param composite CompositeEntity
--- @param config PlatformCombinatorConfig
local function create_output_combinator(entity, composite, config)
    local output_combinator = hidden.create_entity(composite, config.hidden_id, {
        name = 'constant-combinator',
        position = {0, 0},
        force = entity.force,
    })
    config.output_combinator = output_combinator

    local combinator_red = entity.get_wire_connector(defines.wire_connector_id.combinator_output_red, true) --[[@as LuaWireConnector]]
    local combinator_green = entity.get_wire_connector(defines.wire_connector_id.combinator_output_green, true) --[[@as LuaWireConnector]]

    local output_red = output_combinator.get_wire_connector(defines.wire_connector_id.circuit_red, true) --[[@as LuaWireConnector]]
    local output_green = output_combinator.get_wire_connector(defines.wire_connector_id.circuit_green, true) --[[@as LuaWireConnector]]

    output_red.connect_to(combinator_red, false, defines.wire_origin.script)
    output_green.connect_to(combinator_green, false, defines.wire_origin.script)
end

--- @param entity LuaEntity
--- @param composite CompositeEntity
--- @param config PlatformCombinatorConfig
local function create_interrupt_combinators(entity, composite, config)
    local input_combinator = hidden.create_entity(composite, config.hidden_id, {
        name = 'egladil-void-decider-combinator',
        position = {1, 0},
        force = entity.force,
    })
    config.interrupt_input_combinator = input_combinator

    local cache_combinator = hidden.create_entity(composite, config.hidden_id, {
        name = 'egladil-void-decider-combinator',
        position = {1, -2},
        force = entity.force,
    })
    config.interrupt_cache_combinator = cache_combinator

    local combinator_red = entity.get_wire_connector(defines.wire_connector_id.combinator_input_red, true) --[[@as LuaWireConnector]]
    local combinator_green = entity.get_wire_connector(defines.wire_connector_id.combinator_input_green, true) --[[@as LuaWireConnector]]
    local input_input_red = input_combinator.get_wire_connector(defines.wire_connector_id.combinator_input_red, true) --[[@as LuaWireConnector]]
    local input_input_green = input_combinator.get_wire_connector(defines.wire_connector_id.combinator_input_green, true) --[[@as LuaWireConnector]]

    input_input_red.connect_to(combinator_red, false, defines.wire_origin.script)
    input_input_green.connect_to(combinator_green, false, defines.wire_origin.script)

    local input_output_red = input_combinator.get_wire_connector(defines.wire_connector_id.combinator_output_red, true) --[[@as LuaWireConnector]]
    local cache_input_red = cache_combinator.get_wire_connector(defines.wire_connector_id.combinator_input_red, true) --[[@as LuaWireConnector]]
    local cache_input_green = cache_combinator.get_wire_connector(defines.wire_connector_id.combinator_input_green, true) --[[@as LuaWireConnector]]
    local cache_output_green = cache_combinator.get_wire_connector(defines.wire_connector_id.combinator_output_green, true) --[[@as LuaWireConnector]]

    cache_input_red.connect_to(input_output_red, false)
    cache_input_green.connect_to(cache_output_green, false)

    local cache_control = cache_combinator.get_or_create_control_behavior() --[[@as LuaDeciderCombinatorControlBehavior?]]
    if not cache_control then
        return
    end

    cache_control.parameters = {
        conditions = {signal_utils.condition(cache_signal, '>', 0)},
        outputs = {cache_output},
    }
end

--- @param entity LuaEntity
--- @param composite CompositeEntity
--- @param config PlatformCombinatorConfig
local function configure_inputs(entity, composite, config)
    local interrupt_input_combinator = config.interrupt_input_combinator
    if interrupt_input_combinator and interrupt_input_combinator.valid then
        local control = interrupt_input_combinator.get_or_create_control_behavior() --[[@as LuaDeciderCombinatorControlBehavior?]]
        if control then
            control.parameters = {
                conditions = {signal_utils.condition(config.interrupt_signal, '>', 0)},
                outputs = {cache_output},
            }
        end
    end
end

--- @param entity LuaEntity?
local function on_added(entity)
    if not entity or not entity.valid then
        return
    end

    local composite = composite_entities.create(entity)

    local config = configuration.get(entity) --[[@as PlatformCombinatorConfig]]
    config.hidden_id = hidden.new_id()
    config.schedule_signal = {type='virtual', name='signal-S', quality='normal'}
    config.cant_leave_signal = {type='virtual', name='signal-hourglass', quality='normal'}

    create_output_combinator(entity, composite, config)
    create_interrupt_combinators(entity, composite, config)

    configure_inputs(entity, composite, config)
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

    local config = configuration.get(entity) --[[@as PlatformCombinatorConfig]]

    composite_entities.remove(composite, entity)
    composite_entities.destroy(composite)

    if config then
        hidden.release_id(config.hidden_id)
    end

    configuration.remove(entity)
end

--- @param state defines.space_platform_state
local function is_active_state(state)
    return state == defines.space_platform_state.no_path or
           state == defines.space_platform_state.on_the_path or
           state == defines.space_platform_state.waiting_at_station or
           state == defines.space_platform_state.waiting_for_departure
end

--- @param entity LuaEntity
--- @param composite CompositeEntity
--- @param config PlatformCombinatorConfig
local function trigger_interrupt(entity, composite, config)
    local platform = entity.surface.platform
    if not platform then
        return
    end

    local schedule = platform.get_schedule()

    local in_interrupt = is_active_state(platform.state) and
        schedule.get_record({schedule_index=schedule.current}).created_by_interrupt

    for i=1,schedule.interrupt_count do
        local interrupt = schedule.get_interrupt(i)
        if not interrupt then
            goto continue
        end

        if in_interrupt and not interrupt.inside_interrupt then
            goto continue
        end

        local conditions = interrupt.conditions
        if not conditions or #conditions == 0 then
            goto continue
        end

        if schedule_utils.evaluate_platform_wait_conditions(platform, conditions) then
            log(('Activating interrupt %s for platform %s'):format(interrupt.name, platform.name))
            schedule.activate_interrupt(i)
            break
        end

        ::continue::
    end
end

--- @param entity LuaEntity
--- @param composite CompositeEntity
--- @param config PlatformCombinatorConfig
local function check_interrupt(entity, composite, config)
    local cache_combinator = config.interrupt_cache_combinator
    if not cache_combinator or not cache_combinator.valid then
        return
    end

    local control = cache_combinator.get_or_create_control_behavior() --[[@as LuaDeciderCombinatorControlBehavior?]]
    if not control then
        return
    end

    local parameters = control.parameters
    if not parameters or #parameters.outputs == 0 then
        control.add_output(cache_output)
    end

    if cache_combinator.get_signal(cache_signal, defines.wire_connector_id.combinator_input_red) <= 0 and
       cache_combinator.get_signal(cache_signal, defines.wire_connector_id.combinator_input_green) <= 0 then
        return
    end

    control.remove_output(1)

    trigger_interrupt(entity, composite, config)
end

--- @param entity LuaEntity
--- @param composite CompositeEntity
--- @param config PlatformCombinatorConfig
local function update_signals(entity, composite, config)
    local output_combinator = config.output_combinator
    if not output_combinator or not output_combinator.valid then
        return
    end

    local control = signal_utils.recreate_control_section(output_combinator)
    if not control then
        return
    end

    local platform = entity.surface.platform
    if not platform then
        return
    end

    --- @type LogisticFilter[]
    local signals = {}

    table.insert(signals, {value = 'space-platform', min = platform.index})
    --- table.insert(signals, {value = 'signal-W', min = math.round(platform.weight)})

    if platform.space_connection then
        table.insert(signals, {value = platform.space_connection.name, min = 1})
    end

    local schedule_signal = config.schedule_signal
    if schedule_signal and is_active_state(platform.state) then
        local schedule = platform.get_schedule()

        table.insert(signals, {value = schedule_signal, min = schedule.current})

        local record = schedule.get_record({schedule_index = schedule.current})
        if record then
            table.insert(signals, {value = {name=record.station, type='space-location', quality='normal'}, min = 1})
        end
    end

    if platform.paused then
        table.insert(signals, {value = 'signal-red', min = 1})
    else
        table.insert(signals, {value = 'signal-green', min = 1})
    end

    local cant_leave_signal = config.cant_leave_signal
    if cant_leave_signal and not platform.can_leave_current_location() then
        table.insert(signals, {value = cant_leave_signal, min = 1})
    end

    signal_utils.update_signals(control, signals)
end

--- @param entity LuaEntity?
local function on_update(entity)
    if not entity or not entity.valid then
        return
    end

    local config = configuration.get(entity) --[[@as PlatformCombinatorConfig]]
    if not config then
        return
    end

    local composite = composite_entities.get_for_entity(entity)
    if not composite then
        return
    end

    check_interrupt(entity, composite, config)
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

    local config = configuration.get(entity) --[[@as PlatformCombinatorConfig]]
    if not config then
        return
    end

    gui_utils.add_entity_preview(frame, entity)

    local flow = frame.add({type='flow'})
    local table = flow.add({type='table', column_count=2})

    table.add({
        type = 'choose-elem-button',
        name = 'interrupt-signal',
        elem_type = 'signal',
        signal = config.interrupt_signal,
    })
    table.add({
        type='label',
        caption = {'egladil-interface.trigger-interrupt'},
    })

    flow.add({type='line', direction='vertical'})
    table = flow.add({type='table', column_count=2})

    table.add({
        type = 'choose-elem-button',
        name = 'schedule-signal',
        elem_type = 'signal',
        signal = config.schedule_signal,
    })
    table.add({
        type='label',
        caption = {'egladil-interface.schedule-index'},
    })

    table.add({
        type = 'choose-elem-button',
        name = 'cant-leave-signal',
        elem_type = 'signal',
        signal = config.cant_leave_signal,
    })
    table.add({
        type='label',
        caption = {'egladil-interface.cant-leave'},
    })

    frame.add({type = 'line'})
    gui_utils.add_signals_previews(frame, 'signals-preview', entity, 'io')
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

    local config = configuration.get(entity) --[[@as PlatformCombinatorConfig]]
    if not config then
        return
    end

    local refresh = false
    if element.name == 'retarget' then
        refresh = true
    elseif element.name:sub(1, 4) == 'inv-' then
        local index = tonumber(element.name:sub(5)) --[[@as defines.inventory?]]
        if index then
            refresh = true
        end
    end

    if refresh then
        configure_inputs(entity, composite, config)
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

    local config = configuration.get(entity) --[[@as PlatformCombinatorConfig]]
    if not config then
        return
    end

    local refresh = false
    if element.name == 'interrupt-signal' then
        config.interrupt_signal = (element.elem_type == 'signal') and element.elem_value or nil --[[@as SignalID?]]
        refresh = true
    elseif element.name == 'schedule-signal' then
        config.schedule_signal = (element.elem_type == 'signal') and element.elem_value or nil --[[@as SignalID?]]
        refresh = true
    elseif element.name == 'cant-leave-signal' then
        config.cant_leave_signal = (element.elem_type == 'signal') and element.elem_value or nil --[[@as SignalID?]]
        refresh = true
    end

    if refresh then
        configure_inputs(entity, composite, config)
        update_signals(entity, composite, config)
        rebuild_gui_content(window, entity)
    end
end)

--- @param entity LuaEntity
--- @return SerializedPlatformCombinatorConfig?
local function serialize_config(entity)
    local config = configuration.get(entity) --[[@as PlatformCombinatorConfig]]
    if not config then
        return nil
    end

    --- @type SerializedPlatformCombinatorConfig
    local serialized = {
        interrupt_signal=config.interrupt_signal and table.deep_copy(config.interrupt_signal),
        schedule_signal=config.schedule_signal and table.deep_copy(config.schedule_signal),
        cant_leave_signal=config.cant_leave_signal and table.deep_copy(config.cant_leave_signal),
    }

    return serialized
end

--- @param entity LuaEntity
--- @param serialized SerializedPlatformCombinatorConfig
local function apply_config(entity, serialized)
    local composite = composite_entities.get_for_entity(entity)
    if not composite then
        return
    end

    local config = configuration.get(entity) --[[@as PlatformCombinatorConfig]]
    if not config then
        return
    end

    config.interrupt_signal = serialized.interrupt_signal and table.deep_copy(serialized.interrupt_signal)
    config.schedule_signal = serialized.schedule_signal and table.deep_copy(serialized.schedule_signal)
    config.cant_leave_signal = serialized.cant_leave_signal and table.deep_copy(serialized.cant_leave_signal)

    configure_inputs(entity, composite, config)
    update_signals(entity, composite, config)
end

--- @param entity LuaEntity
--- @param source LuaEntity
local function copy_other(entity, source)
    local composite = composite_entities.get_for_entity(entity)
    if not composite then
        return
    end

    local config = configuration.get(entity) --[[@as PlatformCombinatorConfig]]
    if not config then
        return
    end

    configure_inputs(entity, composite, config)
    update_signals(entity, composite, config)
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
    on_window_opened=on_window_opened,
    update_window=update_window,
}
