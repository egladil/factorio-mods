
local name = 'egladil-electric-network-sensor'

local FlowStatisticsMode = signal_utils.FlowStatisticsMode

--- @class ElectricNetworkSensorConfig
--- @field target_entity LuaEntity?
--- @field max boolean?
--- @field mode FlowStatisticsMode
--- @field sum_signal SignalID?
--- @field log_signal SignalID?

--- @class SerializedElectricNetworkSensorConfig
--- @field max boolean?
--- @field mode FlowStatisticsMode
--- @field sum_signal SignalID?
--- @field log_signal SignalID?

--- @param entity LuaEntity
--- @return LuaEntity?
local function find_target(entity)
    local target_pos = position.add(entity.position, position.from_direction(entity.direction, 1))

    local entities = entity.surface.find_entities({target_pos, target_pos})

    for _, target in pairs(entities) do
        if target.type == 'electric-pole' then
            return target
        end
    end
end

--- @param entity LuaEntity
--- @param config ElectricNetworkSensorConfig
--- @return LuaEntity?
local function retarget(entity, config)
    local target = config.target_entity
    if not target or not target.valid then
        target = find_target(entity)
        config.target_entity = target
    end
end

local function get_max_production(name, quality)
    local prototype = prototypes.entity[name]
    if not prototype then
        return -1
    end

    local source = prototype.electric_energy_source_prototype
    if not source then
        return -2
    end

    return prototype.get_max_energy_production(quality) or 0
end

local function get_max_consumption(name, quality)
    local prototype = prototypes.entity[name]
    if not prototype then
        return -1
    end

    local source = prototype.electric_energy_source_prototype
    if not source then
        return -2
    end

    return (prototype.get_max_energy_usage(quality) or 0) + source.drain
end

local function get_max_storage(name, quality)
    return 0
end

--- @param entity LuaEntity?
local function on_added(entity)
    if not entity or not entity.valid then
        return
    end

    local config = configuration.get(entity) --[[@as ElectricNetworkSensorConfig]]
    config.mode = FlowStatisticsMode.Output
    config.sum_signal = {type='virtual', name='signal-lightning', quality='normal'}
    config.log_signal = {type='virtual', name='signal-circumflex-accent', quality='normal'}

    entity.rotatable = false

    retarget(entity, config)
end

--- @param entity LuaEntity?
local function on_removed(entity)
    if not entity or not entity.valid then
        return
    end

    configuration.remove(entity)
end

--- @param entity LuaEntity
--- @param config ElectricNetworkSensorConfig
local function update_signals(entity, config)
    local control = signal_utils.recreate_control_section(entity)
    if not control then
        return
    end

    --- @type LuaFlowStatistics?
    local flow_statistics

    local target = config.target_entity
    if target and target.valid then
        flow_statistics = target.electric_network_statistics
    elseif entity.surface.has_global_electric_network then
        flow_statistics = entity.surface.global_electric_network_statistics
    end

    if not flow_statistics then
        return
    end

    local converter
    if config.max then
        local get_max
        if config.mode == FlowStatisticsMode.Storage then
            get_max = get_max_storage
        elseif config.mode == FlowStatisticsMode.Input then
            get_max = get_max_consumption
        else
            get_max = get_max_production
        end

        converter = function(name, quality, value)
            if value <= 0 then
                return value
            end

            local per_entity = get_max(name, quality) * 60
            return value * per_entity
        end
    end

    --- @type LogisticFilter[]
    local signals = {}
    local sum = signal_utils.flow_to_signals(signals, flow_statistics, config.max, config.mode, converter)

    if config.sum_signal then
        table.insert(signals, {
            value = config.sum_signal,
            min = sum,
        })
    end

    signal_utils.log_scale_if_needed(signals, sum, config.log_signal)

    signal_utils.update_signals(control, signals)
end

--- @param entity LuaEntity?
local function on_update(entity)
    if not entity or not entity.valid then
        return
    end

    local config = configuration.get(entity) --[[@as ElectricNetworkSensorConfig]]
    if not config then
        return
    end

    update_signals(entity, config)
end

--- @param window LuaGuiElement
--- @param entity LuaEntity
local function rebuild_gui_content(window, entity)
    local frame = gui_utils.get_or_create_main_frame(window)

    frame.clear()

    local config = configuration.get(entity) --[[@as ElectricNetworkSensorConfig]]
    if not config then
        return
    end

    local target = config.target_entity
    if not target or not target.valid then
        target = retarget(entity, config)
    end

    gui_utils.add_entity_preview(frame, target or entity)

    local table = frame.add({type='table', column_count=3})
    table.add({
        type='label',
        caption = {'egladil-interface.electric-cur-max'},
    })
    table.add({type='label', caption='  '})
    table.add({
        type = 'switch',
        name = 'cur-max',
        left_label_caption = {'egladil-interface.electric-cur'},
        right_label_caption = {'egladil-interface.electric-max'},
        switch_state = config.max and 'right' or 'left',
    })
    table.add({
        type='label',
        caption = {'egladil-interface.flow-category'},
    })
    table.add({type='label', caption='  '})
    table.add({
        type = 'switch',
        name = 'mode',
        allow_none_state = true,
        left_label_caption = {'egladil-interface.flow-category-output'},
        right_label_caption = {'egladil-interface.flow-category-input'},
        switch_state = (config.mode == FlowStatisticsMode.Output and 'left') or (config.mode == FlowStatisticsMode.Storage and 'none') or 'right',
    })

    table = frame.add({type='table', column_count=2})
    table.add({
        type = 'choose-elem-button',
        name = 'sum-signal',
        elem_type = 'signal',
        signal = config.sum_signal,
    })
    table.add({
        type='label',
        caption = {'egladil-interface.total-flow'},
    })
    table.add({
        type = 'choose-elem-button',
        name = 'log-signal',
        elem_type = 'signal',
        signal = config.log_signal,
    })
    table.add({
        type='label',
        caption = {'egladil-interface.log-scale'},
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

    local config = configuration.get(entity) --[[@as ElectricNetworkSensorConfig]]
    if not config then
        return
    end

    local refresh = false
    --if element.name == 'retarget' then
    --    refresh = true
    --end

    if refresh then
        update_signals(entity, config)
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

    local config = configuration.get(entity) --[[@as ElectricNetworkSensorConfig]]
    if not config then
        return
    end

    local refresh = false
    if element.name == 'cur-max' then
        if element.switch_state == 'right' then
            config.max = true
        else
            config.max = nil
        end
        refresh = true
    elseif element.name == 'mode' then
        if element.switch_state == 'left' then
            config.mode = FlowStatisticsMode.Output
        elseif element.switch_state == 'right' then
            config.mode = FlowStatisticsMode.Input
        else
            config.mode = FlowStatisticsMode.Storage
        end
        refresh = true
    elseif element.name == 'sum-signal' then
        config.sum_signal = (element.elem_type == 'signal') and element.elem_value or nil --[[@as SignalID?]]
        refresh = true
    elseif element.name == 'log-signal' then
        config.log_signal = (element.elem_type == 'signal') and element.elem_value or nil --[[@as SignalID?]]
        refresh = true
    end

    if refresh then
        update_signals(entity, config)
        rebuild_gui_content(window, entity)
    end
end)

--- @param entity LuaEntity
--- @return SerializedElectricNetworkSensorConfig?
local function serialize_config(entity)
    local config = configuration.get(entity) --[[@as ElectricNetworkSensorConfig]]
    if not config then
        return nil
    end

    --- @type SerializedElectricNetworkSensorConfig
    local serialized = {
        max = config.max,
        mode = config.mode,
        sum_signal = config.sum_signal and table.deep_copy(config.sum_signal) or nil,
        log_signal = config.log_signal and table.deep_copy(config.log_signal) or nil,
    }

    return serialized
end

--- @param entity LuaEntity
--- @param serialized SerializedElectricNetworkSensorConfig
local function apply_config(entity, serialized)
    local config = configuration.get(entity) --[[@as ElectricNetworkSensorConfig]]
    if not config then
        return
    end

    local target = config.target_entity
    if not target or not target.valid then
        retarget(entity, config)
    end

    config.max = serialized.max
    config.mode = serialized.mode
    config.sum_signal = serialized.sum_signal and table.deep_copy(serialized.sum_signal)
    config.log_signal = serialized.log_signal and table.deep_copy(serialized.log_signal)

    update_signals(entity, config)
end

--- @param entity LuaEntity
--- @param source LuaEntity
local function copy_other(entity, source)
    local config = configuration.get(entity) --[[@as ElectricNetworkSensorConfig]]
    if not config then
        return
    end

    update_signals(entity, config)
end

--- @param entity LuaEntity
--- @param constructed LuaEntity
local function adjacent_construction(entity, constructed)
    local config = configuration.get(entity) --[[@as ElectricNetworkSensorConfig]]
    if not config then
        return
    end

    retarget(entity, config)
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
