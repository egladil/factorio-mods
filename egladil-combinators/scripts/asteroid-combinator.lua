
local spawn_ratio = 3600

local function lerp(first, second, distance)
    local diff = second.distance - first.distance
    if diff <= 0.000001 then
        return first.distance
    end

    local amount = (distance - first.distance) / diff

    return math.lerp(first.probability, second.probability, amount)
end

--- @param spawn SpaceLocationAsteroidSpawnDefinition|SpaceConnectionAsteroidSpawnDefinition.struct
local function make_default_signal(spawn)
    return {value = {name=spawn.asteroid, type=spawn.type}, min = 0}
end

--- @param signals LogisticFilter[]
--- @param space_location LuaSpaceLocationPrototype
--- @param scale float
local function add_space_location_signals(signals, space_location, scale)
    local asteroids = space_location.asteroid_spawn_definitions
    if not asteroids then
        return
    end

    for _, spawn in pairs(asteroids) do
        local signal = signals[spawn.asteroid] or make_default_signal(spawn)
        signals[spawn.asteroid] = signal

        signal.min = signal.min + spawn.probability * scale
    end
end

--- @param signals LogisticFilter[]
--- @param space_connection LuaSpaceConnectionPrototype
--- @param distance float
local function add_space_connection_signals(signals, space_connection, distance)
    local asteroids = space_connection.asteroid_spawn_definitions
    if not asteroids then
        return
    end

    for _,spawn in pairs(asteroids) do
        local signal = signals[spawn.asteroid] or make_default_signal(spawn)
        signals[spawn.asteroid] = signal

        local first = nil
        local second = nil

        for _,point in pairs(spawn.spawn_points) do
            if point.distance <= distance then
                if not first or first.distance < point.distance then
                    first = point
                end
            end
            if point.distance >= distance then
                if not second or second.distance > point.distance then
                    second = point
                end
            end
        end

        first = first or {probability=0, distance=0}
        second = second or {probability=0, distance=1}

        signal.min = signal.min + lerp(first, second, distance)
    end

    --- @param location LuaSpaceLocationPrototype
    --- @param local_distance float
    local add_from_location = function(location, local_distance)
        if location.asteroid_spawn_influence <= 0 or location.asteroid_spawn_influence < local_distance then
            return
        end

        add_space_location_signals(signals, location, 1 - local_distance / location.asteroid_spawn_influence)
    end

    add_from_location(space_connection.from, distance)
    add_from_location(space_connection.to, 1 - distance)
end

--- @param entity LuaEntity?
local function update_combinator(entity)
    if not entity or not entity.valid then
        return
    end

    local platform = entity.surface.platform
    if not platform then
        return
    end

    local section = signal_utils.recreate_control_section(entity)
    if not section then
        return
    end

    --- @type LogisticFilter[]
    local signals = {}

    if platform.space_location then
        add_space_location_signals(signals, platform.space_location, 1)
    elseif platform.space_connection then
        add_space_connection_signals(signals, platform.space_connection, platform.distance)
    end

    for _, signal in pairs(signals) do
        signal.min = math.round(signal.min * spawn_ratio)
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
    name = 'egladil-asteroid-combinator',
    update=update_combinator,
    on_window_opened=on_window_opened,
    update_window=update_window,
}
