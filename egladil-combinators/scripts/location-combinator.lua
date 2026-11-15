
--- @param entity LuaEntity?
local function update_combinator(entity)
    if not entity or not entity.valid then
        return
    end

    local surface = entity.surface
    if not surface then
        return
    end

    local section = signal_utils.recreate_control_section(entity)
    if not section then
        return
    end

    --- @type LogisticFilter[]
    local signals = {}

    table.insert(signals, {value = 'signal-S', min = surface.index})
    table.insert(signals, {value = 'signal-X', min = math.round(entity.position.x or entity.position[1])})
    table.insert(signals, {value = 'signal-Y', min = math.round(entity.position.y or entity.position[2])})

    local platform = surface.platform
    if platform then
        table.insert(signals, {value = 'space-platform', min = platform.index})
    end

    local planet = surface.planet
    if planet then
        table.insert(signals, {value = {type='space-location', name=planet.name}, min = 1})
    end

    signal_utils.update_signals(section, signals)
end

--- @param window LuaGuiElement
--- @param entity LuaEntity
local function rebuild_gui_content(window, entity)
    local frame = gui_utils.get_or_create_main_frame(window)

    frame.clear()

    gui_utils.add_entity_preview(frame, entity)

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

---@type CombinatorInfo
return {
    name = 'egladil-location-combinator',
    on_added=function(event, entity) update_combinator(entity) end,
    on_window_opened=on_window_opened,
    update_window=update_window,
}
