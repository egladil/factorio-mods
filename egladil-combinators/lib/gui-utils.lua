
local signal_utils = require('lib.signal-utils')

local gui_utils = {}


--- @param player LuaPlayer
--- @param name string
function gui_utils.create_entity_window(player, name)
    local player_gui = player.gui.screen

    local window = player_gui[name] --- @type LuaGuiElement?
    if window then
        window.destroy()
    end

    window = player_gui.add({
        type = 'frame',
        name = name,
        direction = 'vertical',
    })
    window.auto_center = true

    local flow = window.add({
        type = 'flow',
        style = 'frame_header_flow',
    })
    flow.drag_target = window

    flow.add({
        type = 'label',
        style = 'flib_frame_title',
        caption = {('entity-name.%s'):format(name)},
        ignored_by_interaction = true,
    })

    flow.add({
        type = 'empty-widget',
        style = 'flib_titlebar_drag_handle',
        ignored_by_interaction = true,
    })

    flow.add({
        type = 'sprite-button',
        name = 'close',
        style = 'frame_action_button',
        sprite = 'utility/close',
        hovered_sprite = 'utility/close_black',
        clicked_sprite = 'utility/close_black',
        mouse_button_filter = { 'left' },
        tooltip = { 'gui.close-instruction' },
    })

    return window
end

--- @type table<string, defines.relative_gui_type>
local entity_type_to_relative = {
    ['accumulator'] = defines.relative_gui_type.accumulator_gui,
    ['agriculture-tower'] = defines.relative_gui_type.agriculture_tower_gui,
    ['arithmetic-combinator'] = defines.relative_gui_type.arithmetic_combinator_gui,
    ['assembling-machine'] = defines.relative_gui_type.assembling_machine_gui,
    ['asteroid-collector'] = defines.relative_gui_type.asteroid_collector_gui,
    ['beacon'] = defines.relative_gui_type.beacon_gui,
    ['boiler'] = defines.relative_gui_type.boiler_gui,
    ['car'] = defines.relative_gui_type.car_gui,
    ['cargo-landing-pad'] = defines.relative_gui_type.cargo_landing_pad_gui,
    ['constant-combinator'] = defines.relative_gui_type.constant_combinator_gui,
    ['container'] = defines.relative_gui_type.container_gui,
    ['decider-combinator'] = defines.relative_gui_type.decider_combinator_gui,
    ['display-panel'] = defines.relative_gui_type.display_panel_gui,
    ['electric-energy-interface'] = defines.relative_gui_type.electric_energy_interface_gui,
    ['furnace'] = defines.relative_gui_type.furnace_gui,
    ['heat-interface'] = defines.relative_gui_type.heat_interface_gui,
    ['heat-pipe'] = defines.relative_gui_type.heat_pipe_gui,
    ['infinity-pipe'] = defines.relative_gui_type.infinity_pipe_gui,
    ['inserter'] = defines.relative_gui_type.inserter_gui,
    ['lab'] = defines.relative_gui_type.lab_gui,
    ['lamp'] = defines.relative_gui_type.lamp_gui,
    ['linked-container'] = defines.relative_gui_type.linked_container_gui,
    ['loader'] = defines.relative_gui_type.loader_gui,
    ['market'] = defines.relative_gui_type.market_gui,
    ['mining-drill'] = defines.relative_gui_type.mining_drill_gui,
    ['pipe'] = defines.relative_gui_type.pipe_gui,
    ['power-switch'] = defines.relative_gui_type.power_switch_gui,
    ['programmable-speaker'] = defines.relative_gui_type.programmable_speaker_gui,
    ['pump'] = defines.relative_gui_type.pump_gui,
    ['radar'] = defines.relative_gui_type.radar_gui,
    ['reactor'] = defines.relative_gui_type.reactor_gui,
    ['resource'] = defines.relative_gui_type.resource_entity_gui,
    ['roboport'] = defines.relative_gui_type.roboport_gui,
    ['rocket-silo'] = defines.relative_gui_type.rocket_silo_gui,
    ['selector-combinator'] = defines.relative_gui_type.selector_combinator_gui,
}

--- @param player LuaPlayer
--- @param entity_type string
--- @param name string
function gui_utils.create_entity_sidebar(player, entity_type, name)
    local gui_type = entity_type_to_relative[entity_type]
    if not gui_type then
        return nil
    end

    local player_gui = player.gui.relative

    local window = player_gui[name] --- @type LuaGuiElement?
    if window then
        window.destroy()
    end

    window = player_gui.add({
        type = 'frame',
        name = name,
        direction = 'vertical',
        anchor = {
            gui = gui_type,
            position = defines.relative_gui_position.bottom,
        },
    })

--[[
    local flow = window.add({
        type = 'flow',
        style = 'frame_header_flow',
    })

    flow.add({
        type = 'label',
        style = 'flib_frame_title',
        caption = {('entity-name.%s'):format(name)},
    })
]]--

    return window
end

--- @param window LuaGuiElement
function gui_utils.get_or_create_main_frame(window)
    local frame = window['main']
    if not frame then
        frame = window.add({
            type = 'frame',
            name = 'main',
            style = 'entity_frame',
            direction = 'vertical',
        })
    end

    return frame
end

--- @param element LuaGuiElement
--- @param name string
--- @return LuaGuiElement?
function gui_utils.find_parent_frame(element, name)
    while element do
        if element.type == 'frame' and element.name == name then
            break
        end
        element = element.parent
    end

    return element
end

--- @param frame LuaGuiElement
--- @param entity LuaEntity?
function gui_utils.add_entity_preview(frame, entity)
    local preview_frame = frame.add({
        type = 'frame',
        style = 'deep_frame_in_shallow_frame',
    })

    local preview = preview_frame.add({
        type = 'entity-preview',
        style = 'wide_entity_button',
    })

    preview.entity = entity

    return preview
end

--- @param frame LuaGuiElement
--- @param name string
--- @param signals table<string, SignalID>
--- @param order flib.Array<string>
--- @param captions (string|table<string, LocalisedString>)?
--- @param tooltips (string|table<string, LocalisedString>)?
function gui_utils.add_signal_selection_table(frame, name, signals, order, captions, tooltips)
    local table = frame.add({
        type='table',
        name=name,
        column_count=2
    })

    local caption_prefix = type(captions) == 'string' and captions
    local caption_table = type(captions) == 'table' and captions

    local tooltip_prefix = type(tooltips) == 'string' and tooltips
    local tooltip_table = type(tooltips) == 'table' and tooltips

    for _,key in pairs(order) do
        local caption
        if caption_table then
            caption = caption_table[key]
        elseif caption_prefix then
            caption = {('egladil-interface.%s-%s'):format(caption_prefix, key)}
        end

        local tooltip
        if tooltip_table then
            tooltip = tooltip_table[key]
        elseif tooltip_prefix then
            tooltip = {('egladil-interface.%s-%s'):format(tooltip_prefix, key)}
        end

        table.add({
            type = 'choose-elem-button',
            name = key,
            elem_type = 'signal',
            signal = signals[key],
        })
        table.add({
            type='label',
            caption = caption or {('egladil-interface.%s'):format(key)},
            tooltip = tooltip and {tooltip} or nil,
        })
    end

    return table
end

--- @param element LuaGuiElement
--- @param name string
--- @param signals table<string, SignalID>
function gui_utils.on_signal_elem_changed(element, name, signals)
    if element.type ~= 'choose-elem-button' or element.elem_type ~= 'signal' then
        return false
    end

    local parent = element.parent
    if not parent or parent.name ~= name then
        return false
    end

    signals[element.name] = element.elem_value --[[@as SignalID?]]

    return true
end

--- @param signal SignalID
local function get_signal_sprite(signal)
    if not signal.name then
        return 'virtual-signal/signal-unknown'
    end

    local type = signal.type or 'item'
    if type == 'virtual' then
        type = 'virtual-signal'
    end

    return ('%s/%s'):format(type, signal.name)
end

--- @param signal SignalID
--- @return string?
local function get_signal_quality(signal)
    if not signal.quality then
        return nil
    end

    if type(signal.quality) == 'string' then
        return signal.quality
    end

    return signal.quality.name
end

--- @param signal SignalID
--- @return LocalisedString?
local function get_signal__localised_name(signal)
    if not signal.name then
        return nil
    end

    local type = signal.type or 'item'
    if type == 'virtual' then
        type = 'virtual_signal'
    else
        type = type:gsub('-', '_')
    end

    local prototype = prototypes[type][signal.name]
    return prototype.localised_name
end

--- @param signal SignalID
--- @return ElemID?
local function get_signal_elem_tooltip(signal)
    if not signal.name then
        return nil
    end

    local type = signal.type or 'item'
    local signal_type
    if type == 'virtual' then
        type = 'signal'
        signal_type = 'virtual'
    end

    local quality
    if signal.quality and (type == 'item' or type == 'entity' or type == 'recipe' or type == 'equipment') then
        quality = signal.quality
        type = type .. '-with-quality'
    end

    return {type = type, name = signal.name, signal_type = signal_type, quality = quality}
end

--- @param element LuaGuiElement
--- @param wire_type defines.wire_type
--- @param signals Signal[]?
function gui_utils.update_signals_preview(element, wire_type, signals)
    element.clear()

    if not signals or #signals == 0 then
        return
    end

    local style = table.inverted(defines.wire_type)[wire_type] .. '_circuit_network_content_slot'
    for i, signal in ipairs(signals) do
        element.add{
            type = 'sprite-button',
            sprite = get_signal_sprite(signal.signal),
            quality = get_signal_quality(signal.signal),
            number = signal.count,
            tooltip = get_signal__localised_name(signal.signal),
            elem_tooltip = get_signal_elem_tooltip(signal.signal),
            style = style,
        }

        if i >= 100 then
            break
        end
    end
end

--- @param element LuaGuiElement
--- @param entity LuaEntity
--- @param wires defines.wire_connector_id[]?
function gui_utils.update_signals_previews(element, entity, wires)
    if not wires then
        wires = signal_utils.get_wires(entity)
    end

    for _,wire in pairs(wires) do
        local wire_name = signal_utils.connector_names[wire]
        local wire_type = signal_utils.wire_types[wire]
        if not wire or not wire_type then
            goto continue
        end

        local preview = gui_utils.find_by_name(element, wire_name)
        if not preview then
            goto continue
        end

        local signals = entity.get_signals(wire)
        gui_utils.update_signals_preview(preview, wire_type, signals)

        ::continue::
    end
end

--- @param element LuaGuiElement
--- @param name string
--- @param wire_type defines.wire_type
--- @param signals Signal[]?
function gui_utils.add_signals_preview(element, name, wire_type, signals)
    local scroll = element.add{
        type = 'scroll-pane',
        direction = 'vertical',
        horizontal_scroll_policy = 'never',
        vertical_scroll_policy = 'auto-and-reserve-space',
        style = 'deep_slots_scroll_pane',
    }

    scroll.style.width = 400

    local table = scroll.add{
        type = 'table',
        name = name,
        style = 'filter_slot_table',
        column_count = 10,
    }

    table.style.vertical_spacing = 4

    gui_utils.update_signals_preview(table, wire_type, signals)

    return table
end

--- @param element LuaGuiElement
--- @param name string
--- @param entity LuaEntity
--- @param caption 'input'|'output'|'io'
--- @param wires defines.wire_connector_id[]?
function gui_utils.add_signals_previews(element, name, entity, caption, wires)
    if not wires then
        wires = signal_utils.get_wires(entity, caption)
    end

    local column_count = (caption == 'io') and 2 or 1
    local table = element.add{type = 'table', name = name, column_count = column_count, vertical_centering = false}

    if caption == 'io' then
        table.add{type = 'label', caption = {'egladil-interface.combinator-input'}}
        table.add{type = 'label', caption = {'egladil-interface.combinator-output'}}
    elseif caption == 'input' then
        table.add{type = 'label', caption = {'egladil-interface.combinator-input'}}
    elseif caption == 'output' then
        table.add{type = 'label', caption = {'egladil-interface.combinator-output'}}
    end

    for _,wire in pairs(wires) do
        local wire_name = signal_utils.connector_names[wire]
        local wire_type = signal_utils.wire_types[wire]
        if not wire or not wire_type then
            goto continue
        end

        local signals = entity.get_signals(wire)
        gui_utils.add_signals_preview(table, wire_name, wire_type, signals)

        ::continue::
    end

    return table
end

--- @param element LuaGuiElement
--- @param name string
--- @return LuaGuiElement?
function gui_utils.find_by_name(element, name)
    local child = element[name]
    if child then
        return child
    end

    for _, child in pairs(element.children) do
        local found = gui_utils.find_by_name(child, name)
        if found then
            return found
        end
    end

    return nil
end

return gui_utils
