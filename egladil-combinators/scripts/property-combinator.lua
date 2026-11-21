
local name = 'egladil-property-combinator'

--- @class CustomPropertySignals
--- @field pollution SignalID?
--- @field solar_power SignalID?
--- @field daytime SignalID?
--- @field darkness SignalID?

--- @alias SurfacePropertySignals table<string, SignalID>

--- @class PropertyCombinatorConfig
--- @field custom_properties CustomPropertySignals
--- @field surface_properties SurfacePropertySignals

--- @class SerializedPropertyCombinatorConfig
--- @field custom_properties CustomPropertySignals
--- @field surface_properties SurfacePropertySignals

local custom_property_order = {'pollution', 'solar_power', 'daytime', 'darkness'}

local surface_property_prototypes = {}
local surface_property_captions = {}
for name, prototype in pairs(prototypes.surface_property) do
    surface_property_captions[name] = prototype.localised_name
    if not prototype.hidden then
        table.insert(surface_property_prototypes, prototype)
    end
end
table.sort(surface_property_prototypes, function(a, b)
    if a.order and b.order and a.order ~= b.order then
        return a.order < b.order
    else
        return a.name < b.name
    end
end)
local surface_property_order = {}
for _,prototype in pairs(surface_property_prototypes) do
    table.insert(surface_property_order, prototype.name)
end

--- @param entity LuaEntity
--- @param signals LogisticFilter[]
--- @param custom_properties CustomPropertySignals
local function add_custom_properties(entity, signals, custom_properties)
    local surface = entity.surface

    if custom_properties.pollution then
        local pollution = math.round(surface.get_pollution(entity.position))
        if pollution ~= 0 then
            table.insert(signals, {value = custom_properties.pollution, min = pollution})
        end
    end

    if custom_properties.solar_power then
        local solar_power = 0
        local platform = surface.platform
        if platform then
            if platform.space_location then
                solar_power = platform.space_location.solar_power_in_space
            elseif platform.space_connection then
                local space_connection = platform.space_connection
                solar_power = math.lerp(space_connection.from.solar_power_in_space, space_connection.to.solar_power_in_space, platform.distance)
            end
        else
            solar_power = surface.get_property('solar-power')
        end
        solar_power = math.round(surface.solar_power_multiplier * solar_power)
        if solar_power ~= 0 then
            table.insert(signals, {value = custom_properties.solar_power, min = solar_power})
        end
    end

    if custom_properties.daytime and not surface.always_day then
        table.insert(signals, {value = custom_properties.daytime, min = math.round(surface.daytime * surface.ticks_per_day)})
    end

    if custom_properties.darkness then
        table.insert(signals, {value = custom_properties.darkness, min = math.round(surface.darkness * 100)})
    end
end

--- @param entity LuaEntity
--- @param signals LogisticFilter[]
--- @param surface_properties SurfacePropertySignals
local function add_surface_properties(entity, signals, surface_properties)
    local surface = entity.surface

    for name,property in pairs(prototypes.surface_property) do
        local signal = surface_properties[name]
        if signal then
            local value = math.round(surface.get_property(property))
            if value ~= 0 then
                table.insert(signals, {value = signal, min = value})
            end
        end
    end
end

--- @param entity LuaEntity
--- @param config PropertyCombinatorConfig
local function update_signals(entity, config)
    local surface = entity.surface
    if not surface then
        return
    end

    local section = signal_utils.recreate_control_section(entity)
    if not section then
        return
    end

    local platform = surface.platform

    --- @type LogisticFilter[]
    local signals = {}

    add_custom_properties(entity, signals, config.custom_properties)
    add_surface_properties(entity, signals, config.surface_properties)

    signal_utils.update_signals(section, signals)
end

--- @param entity LuaEntity?
local function update_combinator(entity)
    if not entity or not entity.valid then
        return
    end

    local config = configuration.get(entity) --[[@as PropertyCombinatorConfig]]

    update_signals(entity, config)
end

--- @param entity LuaEntity?
local function on_added(entity)
    if not entity or not entity.valid then
        return
    end

    --- @type CustomPropertySignals
    local custom_properties = {
        pollution = {type = 'virtual', name = 'signal-P', quality = 'normal'},
        solar_power = {type = 'virtual', name = 'signal-sun', quality = 'normal'},
        daytime = {type = 'virtual', name = 'signal-clock', quality = 'normal'},
        darkness = {type = 'virtual', name = 'signal-moon', quality = 'normal'},
    }

    --- @type SurfacePropertySignals
    local surface_properties = {}
    for _, name in pairs(surface_property_order) do
        if prototypes.virtual_signal[name] then
            surface_properties[name] = {type = 'virtual', name = name, quality = 'normal'}
        end
    end

    local config = configuration.get(entity) --[[@as PropertyCombinatorConfig]]
    config.custom_properties = custom_properties
    config.surface_properties = surface_properties
end

--- @param entity LuaEntity?
local function on_removed(entity)
    if not entity or not entity.valid then
        return
    end

    configuration.remove(entity)
end

--- @param window LuaGuiElement
--- @param entity LuaEntity
local function rebuild_gui_content(window, entity)
    local frame = gui_utils.get_or_create_main_frame(window)

    frame.clear()

    local config = configuration.get(entity) --[[@as PropertyCombinatorConfig]]
    if not config then
        return
    end

    gui_utils.add_entity_preview(frame, entity)

    local flow = frame.add({type = 'flow'})

    gui_utils.add_signal_selection_table(flow, 'custom-properties', config.custom_properties, custom_property_order, 'property')
    flow.add({type = 'line', direction = 'vertical'})
    gui_utils.add_signal_selection_table(flow, 'surface-properties', config.surface_properties, surface_property_order, surface_property_captions)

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

    local config = configuration.get(entity) --[[@as PropertyCombinatorConfig]]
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

    local config = configuration.get(entity) --[[@as PropertyCombinatorConfig]]
    if not config then
        return
    end

    local refresh = false
    if gui_utils.on_signal_elem_changed(element, 'custom-properties', config.custom_properties) then
        refresh = true
    elseif gui_utils.on_signal_elem_changed(element, 'surface-properties', config.surface_properties) then
        refresh = true
    end

    if refresh then
        update_signals(entity, config)
        rebuild_gui_content(window, entity)
    end
end)

--- @param entity LuaEntity
--- @return SerializedPropertyCombinatorConfig?
local function serialize_config(entity)
    local config = configuration.get(entity) --[[@as PropertyCombinatorConfig]]
    if not config then
        return nil
    end

    --- @type SerializedPropertyCombinatorConfig
    local serialized = {
        custom_properties = table.deep_copy(config.custom_properties),
        surface_properties = table.deep_copy(config.surface_properties),
    }

    return serialized
end

--- @param entity LuaEntity
--- @param serialized SerializedPropertyCombinatorConfig
local function apply_config(entity, serialized)
    local config = configuration.get(entity) --[[@as PropertyCombinatorConfig]]
    if not config then
        return
    end

    config.custom_properties = table.deep_copy(serialized.custom_properties)
    config.surface_properties = table.deep_copy(serialized.surface_properties)

    update_signals(entity, config)
end

--- @param entity LuaEntity
--- @param source LuaEntity
local function copy_other(entity, source)
    local config = configuration.get(entity) --[[@as PropertyCombinatorConfig]]
    if not config then
        return
    end

    update_signals(entity, config)
end

---@type CombinatorInfo
return {
    name = name,
    on_added=function(event, entity) on_added(entity) end,
    on_removed=function(event, entity) on_removed(entity) end,
    update=update_combinator,
    serialize_config=serialize_config,
    apply_config=apply_config,
    copy_other=copy_other,
    on_window_opened=on_window_opened,
    update_window=update_window,
}
