
local name = 'egladil-status-panel'
local hidden = hidden_composite.initialize(name, 32, 32)

--- @class StatusPanelSignals
--- @field input SignalID?

--- @alias StatusPanelColorMode 'none'|'range'|'gradient'

--- @class StatusPanelConfig
--- @field hidden_id uint32
--- @field signals StatusPanelSignals
--- @field color_mode StatusPanelColorMode

--- @class SerializedStatusPanelConfig
--- @field signals StatusPanelSignals
--- @field color_mode StatusPanelColorMode

local signal_order = {'input'}
local line_count = 22

local logic_blueprints = {
    -- 1x2
    none = '0eNqVkU1qxDAMhe+iZXEKLck0ya63KJQSnFidETi2sZXQEHz3yknprGdj0JPepx/vMNoFQyTH0O9Ak3cJ+s8dEl2dtkXjLSD0sFLkRRQFTs9FOCuqd8gKyBn8gf4lfylAx8SEJ+YItsEt84hRCv7deLXakK1WT6bSkfg2I9NUTX4eyWn2UToFnwTlXRmj4OvnRsEGfdVKT0MRpzPbKpDBOXo7jHjTK4lbLHfsIGlzoFJJfFNMPDy2YsLCKKDEulxLdvEBoz5HgCex+YXD8gD4A3IWdLB6wzgYTFOk8McjJyh1EqHclRhn0e//pcDqEaUPOO9QwhVjOszN5bWru65p68ubPDn/Asq3pzg=',
    -- 4x4
    range = '0eNrdVm2OmzAQvcv8rEyVBMgH/3qLlaIIGTzJjgQ2sk1aFHGAHqQX60k6hihpu1FVsu3uaoVk8IznzczjMeIERdViY0l7yE5ApdEOsu0JHB20rILNdw1CBkeyvmWLAC3rYBhPRJ+gF0Ba4RfI5v1OAGpPnnCEGTZdrtu6QMsHLtF4qKSiKjoaUpG05B9r9FRGpakL0tIby5ka4xjK6FAGw68+pgI6yKI1p1RksRydawFct7emygt8lEfiYI64oubsVgOSC449WefzaR06DBgByHkZyOJWTINWjiXABw4zrW/aCcAP0PcM3VSyQ5srdKWl5oxHmqE48RMKF/+GwuWLUvjwGhSOWLc4jG9zqLAkhfaPBG6mEXiG/I29n3fb+8i8srhIw65upB0qzuD7129D08+DXV1gMT9HSq0gfOEjsRPnhEU1Jmg6ZqPVPt9bU+ejzrO9rBz+2lUaevhr+INF1P8zQZiTU/Bn/S5I84n2kvu1t36D2ns3epi9ihrS+9Uwn705OaxujqIXUsjsPcwL5uozv8nA1HYuYrEQ853Y8iqS81MSLn6K2ZYOtvjijfmenr3jOcYjjzWXdf3PE1DJArkHsFIfkPdHtG6QTrpcbJLNJl0nyxUvff8DED2Cvg==',
    -- 6x12
    gradient = '0eNrtWu1u2jAUfRf/nEwXm4SSSJu09hlWVUIIBeK21kKSOQ4bqniAvceebE+ye+3wUQodgVDGx5/25sY+vj4+PnGAZ9KPC5EpmWgSPBM5SJOcBJ1nksvHJIwxp8eZIAEZSaULyFCShENM2BaNL2RCiUwi8ZMEbNKlRCRaaiksjLkY95Ji2BcKGsx6i8c4jGTcGKUyaoRK6qeh0HLQGKTDvkxCnSoYKUtzgEoTLAPgm1ceJWMSNNowZCSVGNibbUqgbq3SuNcXT+FIQmfoMUftwe3IIOV440GqXPeqzTAXiIFAuQ6RLJhKmgkV2hLIB+iWFjorKgDfk8kEoLM4HAvVi0Q+UDIr8WQCUDDwKwr5agojMZCRUG/y12BTAlsbEVhiLrG3eNWpTOY9kjln0XPwapiFypQckD+/fhNUkeWyohaViCx8Noaii0T3HlQ67Fkug4cwzsXi4NzzkOCN4R+VEEmVAZxK8LgT94f+dX/QqOMuSvmVWJs7iNW5iPVdxVp1gP3K9a4KtOes0Z+7vf6OQH6fL+L7D7zSq8ssve3Fyi5i3Xatz8knmbPOKFv1HMxb73owv9/rwXwFS9ezhtPh3qSFT2lxr7zJaipyS1X+MobNMX2jokBKrIVazm6wZSj5DregfkgnqRqaZi/25CeTKAxrON0SntPNNs3WAzTpRpumIn53jbbbO2l7/tLkHkzc1R5ci+pvbKH+mzXq93fj0TkMj3cH4/F2DY/M2YnIA/EowsHTNlRO++3qyVOcxbJ7idA/UvXNzActL9CqgCeetSf7/Fsu+XWf8jFZdkKENeu226dX7LJuB1o3Xs/hxj3tww1r1vSc5IfUd61UWezVbLn1mDg/WjNo7M0MVmzsf5rBCgNZvW5ePSZ+HiKv6bWQn7hzXtfjnM5ZaKpdz2uEcxTGeXMiRyi/Ftc8C4FzpxbTdE7bMzmrxzOP4/x0u2wDH4/SBjivxQbO4uzEm7XYwCkdndb81MVima+HfsBM8ZPuDqNN2qKsSzucYmyjJm2bCK6pW0Yu5DhEcE09k3Nn7eC6RPFm7VqIxk3yGm4zVoaQckwD6Ep9k4QOENmcC5FbRvCmjEkfuzumpY/dmclCBgaw1TFTpmvzWD6z1TAsG06NJo+FM1s5w9KZrR1SENtCGBbN7VDMlGrnAjGAl+O2sY2dDXSD2E6SYz28ZBDrgTxOBP9h3u0C71KLIazE/LdglMRhX8DKgimAdoVJjYTKzZJ5Le67vu+13dY1/JlM/gJKcy/6',
}

local internal_value_signal = {type = 'virtual', name = 'signal-X', quality = 'normal'}
local internal_red_signal = {type = 'virtual', name = 'signal-red', quality = 'normal'}
local internal_green_signal = {type = 'virtual', name = 'signal-green', quality = 'normal'}
local internal_blue_signal = {type = 'virtual', name = 'signal-blue', quality = 'normal'}

--- @param entity LuaEntity
--- @param composite CompositeEntity
--- @param config StatusPanelConfig
--- @return {input: LuaEntity, output: LuaEntity}
local function create_logic(entity, composite, config)
    local blueprint = logic_blueprints[config.color_mode]
    if not blueprint then
        error(('Missing logic blueprint: %s'):format(config.color_mode))
    end

    local logic = blueprint_utils.create_logic(hidden, config.hidden_id, composite, {
        string = blueprint,
        position = {16, 16},
        force = entity.force,
    })
    if not logic then
        error(('Could not create blueprint entities: %s'):format(config.color_mode))
    end

    if not logic.input or #logic.input == 0 then
        error(('Missing input: %s'):format(config.color_mode))
    end
    if not logic.output or #logic.output == 0 then
        error(('Missing output: %s'):format(config.color_mode))
    end

    return {input = logic.input[1], output = logic.output[1]}
end

--- @param entity LuaEntity
--- @param composite CompositeEntity
--- @param config StatusPanelConfig
--- @param index integer
local function create_line(entity, composite, config, index)
    local offset = index * 8 / 64
    local variant = 1
    while offset >= 1 do
        offset = offset - 1
        variant = variant + 1
    end

    local pos = position.ensure_explicit(entity.position)
    local line = entity.surface.create_entity{
        name = ('%s-line-%d'):format(name, variant),
        position = {pos.x, pos.y + 1.35 - offset},
        force = entity.force,
    }
    composite_entities.add(composite, line)

    return line
end

--- @param entity LuaEntity
--- @param config StatusPanelConfig
local function update_logic(entity, config)
    local composite = composite_entities.get_for_entity(entity)
    if not composite then
        return
    end

    for _, other in pairs(table.deep_copy(composite.entities)) do
        if other ~= entity then
            composite_entities.remove(composite, other)
            other.destroy()
        end
    end

    local logic = create_logic(entity, composite, config)
    if not logic or not logic.input or not logic.output then
        return
    end

    local input_control = logic.input.get_or_create_control_behavior() --[[@as LuaArithmeticCombinatorControlBehavior]]
    input_control.parameters = meld.meld(input_control.parameters, {first_signal = meld.overwrite(config.signals.input)})

    entity.get_wire_connector(defines.wire_connector_id.circuit_red, true).connect_to(
        logic.input.get_wire_connector(defines.wire_connector_id.combinator_input_red, true),
        false, defines.wire_origin.script
    )
    entity.get_wire_connector(defines.wire_connector_id.circuit_green, true).connect_to(
        logic.input.get_wire_connector(defines.wire_connector_id.combinator_input_green, true),
        false, defines.wire_origin.script
    )

    local output_wire = logic.output.get_wire_connector(defines.wire_connector_id.combinator_output_green, true)

    --- @type flib.Array<LuaEntity>
    local lines = {}
    for i = 1, line_count do
        local line = create_line(entity, composite,  config, i)
        table.insert(lines, line)
    end

    local line_value_step = 100 / line_count

    for i, line in ipairs(lines) do
        line.get_wire_connector(defines.wire_connector_id.circuit_green, true).connect_to(output_wire, false, defines.wire_origin.script)

        local control = line.get_or_create_control_behavior() --[[@as LuaLampControlBehavior]]
        control.circuit_enable_disable = true
        control.circuit_condition = signal_utils.condition(internal_value_signal, '>=', math.round(i * line_value_step)) --[[@as CircuitConditionDefinition]]

        if config.color_mode == 'none' then
            control.use_colors = false
        else
            control.use_colors = true
            control.color_mode = defines.control_behavior.lamp.color_mode.components
            control.red_signal = internal_red_signal
            control.green_signal = internal_green_signal
            control.blue_signal = internal_blue_signal
        end
    end
end

--- @param entity LuaEntity?
local function on_added(entity)
    if not entity or not entity.valid then
        return
    end

    local composite = composite_entities.create(entity)

    --- @type StatusPanelSignals
    local signals = {
        input = {type = 'virtual', name = 'signal-A', quality = 'normal'},
    }

    local config = configuration.get(entity) --[[@as StatusPanelConfig]]
    config.hidden_id = hidden.new_id()
    config.signals = signals
    config.color_mode = 'none'

    update_logic(entity, config)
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

--- @param window LuaGuiElement
--- @param entity LuaEntity
local function rebuild_gui_content(window, entity)
    local frame = gui_utils.get_or_create_main_frame(window)

    frame.clear()

    local config = configuration.get(entity) --[[@as StatusPanelConfig]]
    if not config then
        return
    end

    gui_utils.add_entity_preview(frame, entity)

    local flow = frame.add({type = 'flow', direction = 'horizontal'})

    local sub_flow = flow.add({type = 'flow', direction = 'vertical'})
    gui_utils.add_signal_selection_table(sub_flow, 'signals', config.signals, signal_order, 'status-panel')
    sub_flow.add({type = 'label', caption = {'egladil-interface.status-panel-info'}})

    flow.add({type = 'line', direction = 'vertical'})

    sub_flow = flow.add({type = 'flow', direction = 'vertical'})
    sub_flow.add({type = 'radiobutton', name = 'color-none', state = (config.color_mode == 'none'), caption = {'egladil-interface.status-panel-color-none'}})
    sub_flow.add({type = 'radiobutton', name = 'color-range', state = (config.color_mode == 'range'), caption = {'egladil-interface.status-panel-color-range'}})
    sub_flow.add({type = 'radiobutton', name = 'color-gradient', state = (config.color_mode == 'gradient'), caption = {'egladil-interface.status-panel-color-gradient'}})

    frame.add({type = 'line'})
    gui_utils.add_signals_previews(frame, 'signals-preview', entity, 'input')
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

    local config = configuration.get(entity) --[[@as StatusPanelConfig]]
    if not config then
        return
    end

    local refresh = false
    if element.name == 'color-none' then
        config.color_mode = 'none'
        refresh = true
    elseif element.name == 'color-range' then
        config.color_mode = 'range'
        refresh = true
    elseif element.name == 'color-gradient' then
        config.color_mode = 'gradient'
        refresh = true
    end

    if refresh then
        update_logic(entity, config)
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

    local config = configuration.get(entity) --[[@as StatusPanelConfig]]
    if not config then
        return
    end

    local refresh = false
    if gui_utils.on_signal_elem_changed(element, 'signals', config.signals) then
        refresh = true
    end

    if refresh then
        update_logic(entity, config)
        rebuild_gui_content(window, entity)
    end
end)

--- @param entity LuaEntity
--- @return SerializedStatusPanelConfig?
local function serialize_config(entity)
    local config = configuration.get(entity) --[[@as StatusPanelConfig]]
    if not config then
        return nil
    end

    --- @type SerializedStatusPanelConfig
    local serialized = {
        signals = table.deep_copy(config.signals),
        color_mode = config.color_mode,
    }

    return serialized
end

--- @param entity LuaEntity
--- @param serialized SerializedStatusPanelConfig
local function apply_config(entity, serialized)
    local config = configuration.get(entity) --[[@as StatusPanelConfig]]
    if not config then
        return
    end

    config.signals = table.deep_copy(serialized.signals)
    config.color_mode = serialized.color_mode

    update_logic(entity, config)
end

--- @param entity LuaEntity
--- @param source LuaEntity
local function copy_other(entity, source)
    local config = configuration.get(entity) --[[@as StatusPanelConfig]]
    if not config then
        return
    end

    update_logic(entity, config)
end

---@type CombinatorInfo
return {
    name = name,
    on_added=function(event, entity) on_added(entity) end,
    on_removed=function(event, entity) on_removed(entity) end,
    serialize_config=serialize_config,
    apply_config=apply_config,
    copy_other=copy_other,
    on_window_opened=on_window_opened,
    update_window=update_window,
}
