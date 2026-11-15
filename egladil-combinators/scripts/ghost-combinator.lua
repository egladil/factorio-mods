
local aabb_merge = require('lib.exact_non_overlapping_union')

local combinator_name = 'egladil-ghost-combinator'

--- @alias GhostCountByName table<string, integer>
--- @alias GhostCountByQualityAndName table<string, GhostCountByName>

--- @class LogisticRectangleData
--- @field entity_ghost_counts GhostCountByQualityAndName
--- @field tile_ghost_counts GhostCountByQualityAndName
--- @field item_request_counts GhostCountByQualityAndName
--- @field ghost_ids flib.Array<uint64>
--- @field debug_text LuaRenderObject?

--- @class LogisticNetworkData
--- @field surface LuaSurface
--- @field network LuaLogisticNetwork
--- @field rectangle_index integer
--- @field rectangles AABBRectangleList?
--- @field rectangle_data flib.Array<LogisticRectangleData>
--- @field ghost_rectangle_lookup table<uint64, integer>
--- @field request_tick MapTick

--- @class GhostCombinatorStorage
--- @field network_map table<uint32, LogisticNetworkData>
--- @field network_list flib.Array<uint32>
--- @field next_network integer

local cancel_update_delay = 2 * 60

--- @param rgb integer
--- @param alpha float?
--- @return Color
local function color_from_rgb24(rgb, alpha)
  return {
    r = bit32.band(bit32.rshift(rgb, 16), 0xFF) / 255,
    g = bit32.band(bit32.rshift(rgb, 8), 0xFF) / 255,
    b = bit32.band(rgb, 0xFF) / 255,
    a = alpha or 1,
  }
end

--- @param network_id uint32
--- @param index integer
--- @param ghost_count integer
local function format_debug_text(network_id, index, ghost_count)
    return ('%d-%d: %d'):format(network_id, index, ghost_count)
end

local function get_data()
    local data = storage[combinator_name] --[[@as GhostCombinatorStorage]]
    if not data then
        data = {
            network_map = {},
            network_list = {},
            next_network = 0,
        }
        storage[combinator_name] = data
    end

    return data
end

local function remove_invalid_network_data()
    local data = get_data()

    local to_keep = {}
    local to_remove = {}
    for network_id,network_data in pairs(data.network_map) do
        if network_data.surface.valid and network_data.network.valid then
            table.insert(to_keep, network_id)
        else
            table.insert(to_remove, network_id)
        end
    end

    for _,network_id in pairs(to_remove) do
        data.network_map[network_id] = nil
    end

    data.network_list = to_keep
end

--- @param surface LuaSurface
--- @param network LuaLogisticNetwork
local function get_or_create_network_data(surface, network)
    local data = get_data()

    local result = data.network_map[network.network_id]
    if not result then
        result = {
            surface = surface,
            network = network,
            rectangle_index = 0,
            rectangle_data = {},
            ghost_rectangle_lookup = {},
            request_tick = 0,
        }
        data.network_map[network.network_id] = result
        table.insert(data.network_list, network.network_id)
    end

    return result
end

--- @param network_data LogisticNetworkData
local function rebuild_construction_area(network_data)
    local network = network_data.network
    if not network.valid then
        return
    end

    --- @type AABBRectangleList
    local rectangles = {}
    for _,cell in pairs(network.cells) do
        local pos = position.ensure_explicit(cell.owner.position)
        local radius = cell.construction_radius
        table.insert(rectangles, {
            x1 = pos.x - radius,
            y1 = pos.y - radius,
            x2 = pos.x + radius,
            y2 = pos.y + radius,

        })
    end

    rectangles = aabb_merge.convert(rectangles)

    --- @type AABBRectangleList
    local split_rectangles = {}
    local max_size = settings.global['egladil-logistic-network-rectangle-size'].value

    for _,rectangle in pairs(rectangles) do
        local w = rectangle.x2 - rectangle.x1
        local h = rectangle.y2 - rectangle.y1

        local xc = math.ceil(w / max_size)
        local yc = math.ceil(h / max_size)

        local xs = math.ceil(w / xc)
        local ys = math.ceil(h / yc)

        for x=rectangle.x1,rectangle.x2,xs do
            local x2 = math.min(rectangle.x2, x + xs)
            if x2 - x < 1e-6 then
                goto continue_x
            end

            for y=rectangle.y1,rectangle.y2,ys do
                local y2 = math.min(rectangle.y2, y + ys)
                if y2 - y < 1e-6 then
                    goto continue_y
                end

                table.insert(split_rectangles, {
                    x1 = x,
                    y1 = y,
                    x2 = x2,
                    y2 = y2,
                })

                ::continue_y::
            end

            ::continue_x::
        end
    end

    network_data.rectangles = split_rectangles
end

--- @param rectangle_data flib.Array<LogisticRectangleData>
--- @param min_count integer
--- @param max_count integer
local function ensure_rectangle_data_count(rectangle_data, min_count, max_count)
    min_count = math.min(min_count, max_count)

    while #rectangle_data < min_count do
        table.insert(rectangle_data, {
            entity_ghost_counts = {},
            tile_ghost_counts = {},
            item_request_counts = {},
            ghost_ids = {},
        })
    end
    while #rectangle_data > max_count do
        table.remove(rectangle_data)
    end
end

--- @param network_data LogisticNetworkData
--- @param rectangle_index integer
local function clear_ghosts(network_data, rectangle_index)
    local data = network_data.rectangle_data[rectangle_index]
    if not data then
        return
    end

    for _, unit_number in pairs(data.ghost_ids) do
        network_data.ghost_rectangle_lookup[unit_number] = nil
    end

    data.entity_ghost_counts = {}
    data.tile_ghost_counts = {}
    data.item_request_counts = {}
    data.ghost_ids = {}
end

--- @param entities flib.Array<LuaEntity>
--- @param current_rectangle integer
--- @param ghost_counts GhostCountByQualityAndName
--- @param ghost_ids flib.Array<uint64>
--- @param ghost_rectangle_lookup table<uint64, integer>
local function increment_ghost_counts(entities, current_rectangle, ghost_counts, ghost_ids, ghost_rectangle_lookup)
    for _, entity in pairs(entities) do
        local unit_number = entity.unit_number
        if ghost_rectangle_lookup[unit_number] then
            goto continue
        end

        local name = entity.ghost_name
        local quality = entity.quality.name

        local name_and_count = ghost_counts[quality]
        if not name_and_count then
            name_and_count = {}
            ghost_counts[quality] = name_and_count
        end

        local value = name_and_count[name] or 0
        name_and_count[name] = value + 1

        ghost_rectangle_lookup[unit_number] = current_rectangle
        table.insert(ghost_ids, unit_number)

        ::continue::
    end
end

--- @param entities flib.Array<LuaEntity>
--- @param current_rectangle integer
--- @param ghost_counts GhostCountByQualityAndName
--- @param ghost_ids flib.Array<uint64>
--- @param ghost_rectangle_lookup table<uint64, integer>
local function increment_item_request_counts(entities, current_rectangle, ghost_counts, ghost_ids, ghost_rectangle_lookup)
    for _, entity in pairs(entities) do
        local unit_number = entity.unit_number
        local lookup = ghost_rectangle_lookup[unit_number]
        if lookup and lookup ~= current_rectangle then
            goto continue
        end

        for _,item in pairs(entity.item_requests) do
            local name = item.name
            local quality = item.quality

            local name_and_count = ghost_counts[quality]
            if not name_and_count then
                name_and_count = {}
                ghost_counts[quality] = name_and_count
            end

            local value = name_and_count[name] or 0
            name_and_count[name] = value + item.count
        end

        if not lookup then
            ghost_rectangle_lookup[unit_number] = current_rectangle
            table.insert(ghost_ids, unit_number)
        end

        ::continue::
    end
end

--- @param network_data LogisticNetworkData
local function scan_next_rectangle(network_data)
    local rectangles = network_data.rectangles
    local surface = network_data.surface
    local network = network_data.network

    if not rectangles or #rectangles == 0 or
       not surface.valid or not network.valid or
       network_data.request_tick + cancel_update_delay < game.tick then
        network_data.rectangle_data = {}
        network_data.ghost_rectangle_lookup = {}
        return
    end

    local rectangle_count = #rectangles

    local current_rectangle = network_data.rectangle_index + 1
    if current_rectangle > rectangle_count then
        current_rectangle = 1
    end
    network_data.rectangle_index = current_rectangle

    ensure_rectangle_data_count(network_data.rectangle_data, current_rectangle, rectangle_count)
    local rectangle_data = network_data.rectangle_data[current_rectangle]
    if not rectangle_data then
        return
    end

    clear_ghosts(network_data, current_rectangle)
    local ghost_ids = rectangle_data.ghost_ids
    local ghost_rectangle_lookup = network_data.ghost_rectangle_lookup

    local rectangle = rectangles[current_rectangle]
    local force = network.force

    local entities = surface.find_entities_filtered{
        area = {left_top = {rectangle.x1, rectangle.y1}, right_bottom = {rectangle.x2, rectangle.y2}},
        type = 'entity-ghost',
        force = force,
    }
    increment_ghost_counts(entities, current_rectangle, rectangle_data.entity_ghost_counts, ghost_ids, ghost_rectangle_lookup)
    increment_item_request_counts(entities, current_rectangle, rectangle_data.item_request_counts, ghost_ids, ghost_rectangle_lookup)

    local tiles = surface.find_entities_filtered{
        area = {left_top = {rectangle.x1, rectangle.y1}, right_bottom = {rectangle.x2, rectangle.y2}},
        type = 'tile-ghost',
        force = force,
    }
    increment_ghost_counts(tiles, current_rectangle, rectangle_data.tile_ghost_counts, ghost_ids, ghost_rectangle_lookup)

    local item_requests = surface.find_entities_filtered{
        area = {left_top = {rectangle.x1, rectangle.y1}, right_bottom = {rectangle.x2, rectangle.y2}},
        type = 'item-request-proxy',
        force = force,
    }
    increment_item_request_counts(item_requests, current_rectangle, rectangle_data.item_request_counts, ghost_ids, ghost_rectangle_lookup)

    local debug_text = rectangle_data.debug_text
    if debug_text and debug_text.valid then
        debug_text.text = format_debug_text(network.network_id, current_rectangle, #ghost_ids)
    end
end

--- @param summed_counts GhostCountByQualityAndName
--- @param ghost_counts GhostCountByQualityAndName
local function add_ghost_counts(summed_counts, ghost_counts)
    for quality, name_and_count in pairs(ghost_counts) do
        local name_counts = summed_counts[quality]
        if not name_counts then
            name_counts = {}
            summed_counts[quality] = name_counts
        end

        for name,count in pairs(name_and_count) do
            local value = name_counts[name] or 0
            name_counts[name] = value + count
        end
    end
end

--- @param network_data LogisticNetworkData
local function calc_entity_ghost_counts(network_data)
    --- @type GhostCountByQualityAndName
    local summed_counts = {}
    for _, rectangle_data in pairs(network_data.rectangle_data) do
        add_ghost_counts(summed_counts, rectangle_data.entity_ghost_counts)
    end
    return summed_counts
end

--- @param network_data LogisticNetworkData
local function calc_tile_ghost_counts(network_data)
    --- @type GhostCountByQualityAndName
    local summed_counts = {}
    for _, rectangle_data in pairs(network_data.rectangle_data) do
        add_ghost_counts(summed_counts, rectangle_data.tile_ghost_counts)
    end
    return summed_counts
end

--- @param network_data LogisticNetworkData
local function calc_item_request_counts(network_data)
    --- @type GhostCountByQualityAndName
    local summed_counts = {}
    for _, rectangle_data in pairs(network_data.rectangle_data) do
        add_ghost_counts(summed_counts, rectangle_data.item_request_counts)
    end
    return summed_counts
end

--- @param item_counts GhostCountByQualityAndName
--- @param ghost_counts GhostCountByQualityAndName
--- @param protos table<string, LuaEntityPrototype>|table<string, LuaTilePrototype>
local function add_ghost_placement_items(item_counts, ghost_counts, protos)
    for quality, name_and_count in pairs(ghost_counts) do
        local name_counts = item_counts[quality]
        if not name_counts then
            name_counts = {}
            item_counts[quality] = name_counts
        end

        for name, count in pairs(name_and_count) do
            local prototype = protos[name]
            if not prototype then
                goto continue
            end

            local items_to_place_this = prototype.items_to_place_this
            if  not items_to_place_this or #items_to_place_this == 0 then
                goto continue
            end

            local item = prototype.items_to_place_this[1]
            local name = item.name

            local value = name_counts[name] or 0
            name_counts[name] = value + count * item.count

            ::continue::
        end
    end
end

--- @param network_data LogisticNetworkData
local function calculate_signals(network_data)
    local item_counts = calc_item_request_counts(network_data)

    local entity_counts = calc_entity_ghost_counts(network_data)
    add_ghost_placement_items(item_counts, entity_counts, prototypes.entity)

    local tile_counts = calc_tile_ghost_counts(network_data)
    add_ghost_placement_items(item_counts, tile_counts, prototypes.tile)

    --- @type flib.Array<LogisticFilter>
    local signals = {}
    for quality, name_and_count in pairs(item_counts) do
        for name, count in pairs(name_and_count) do
            table.insert(signals, {
                value = {
                    type = 'item',
                    name = name,
                    quality = quality,
                },
                min = count,
            })
        end
    end

    return signals
end

local function update_combinator(entity)
    if not entity or not entity.valid then
        return
    end

    local control_section = signal_utils.recreate_control_section(entity)
    if not control_section then
        return
    end

    local network = entity.force.find_logistic_network_by_position(entity.position, entity.surface)
    if not network then
        return
    end

    local network_data = get_or_create_network_data(entity.surface, network)

    network_data.request_tick = game.tick
    local signals = calculate_signals(network_data)
    signal_utils.update_signals(control_section, signals)
end

local function on_tick()
    local data = get_data()
    if #data.network_list == 0 then
        return
    end

    local next_network_index = data.next_network + 1
    if next_network_index > #data.network_list then
        next_network_index = 1
    end
    data.next_network = next_network_index

    local network_data = data.network_map[data.network_list[next_network_index]]
    if not network_data then
        return
    end

    if not network_data.rectangles then
        rebuild_construction_area(network_data)
    end

    scan_next_rectangle(network_data)
end

event_manager.register(on_added_events, 'egladil-on-add-roboport', function(event) --- @param event AddedEvent
    local entity = event.entity or event.destination
    if not entity or not entity.valid then
        return
    end

    local cell = entity.logistic_cell
    if not cell then
        return
    end

    local network = cell.logistic_network
    if not network then
        return
    end

    remove_invalid_network_data()
    local network_data = get_or_create_network_data(entity.surface, network)
    network_data.rectangles = nil
end)

event_manager.register(on_removed_events, 'egladil-on-remove-roboport', function(event) --- @param event RemovedEvent
    local entity = event.entity
    if not entity or not entity.valid then
        return
    end

    local cell = entity.logistic_cell
    if not cell then
        return
    end

    local network = cell.logistic_network
    if not network then
        return
    end

    local data = get_data()
    local network_id = network.network_id

    local cells = network.cells
    if #cells == 0 or (#cells == 1 and cells[1] == cell) then
        data.network_map[network_id] = nil
        for i=1,#data.network_list do
            if data.network_list[i] == network_id then
                table.remove(data.network_list, i)
                break
            end
        end
    else
        local network_data = data.network_map[network_id]
        if network_data then
            network_data.rectangles = nil
        end
    end
end)

--- @param element LuaGuiElement
--- @param entity LuaEntity
local function update_scan_progress(element, entity)
    local network = entity.force.find_logistic_network_by_position(entity.position, entity.surface)
    if network then
        local network_data = get_or_create_network_data(entity.surface, network)
        local rectangle_count = network_data.rectangles and #network_data.rectangles or 0
        local next_scan = network_data.rectangle_index or 0
        element.caption = {'egladil-interface.ghost-rectangle-count', next_scan, rectangle_count}
    else
        element.caption = {'ghost-no-network'}
    end
end

--- @param window LuaGuiElement
--- @param entity LuaEntity
local function rebuild_gui_content(window, entity)
    local frame = gui_utils.get_or_create_main_frame(window)

    frame.clear()

    gui_utils.add_entity_preview(frame, entity)

    local progress = frame.add({
        type = 'label',
        name = 'scan-progress',
        caption = {'ghost-no-network'},
    })
    update_scan_progress(progress, entity)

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

    local progress = gui_utils.find_by_name(window, 'scan-progress')
    if progress then
        update_scan_progress(progress, entity)
    end

    local signals = gui_utils.find_by_name(window, 'signals-preview')
    if signals then
        gui_utils.update_signals_previews(signals, entity)
    end
end

local function recalculate_rectangles_next_update()
    local data = get_data()
    for _, network_data in pairs(data.network_map) do
        network_data.rectangles = nil
    end
end

event_manager.register(defines.events.on_runtime_mod_setting_changed, 'egladil-ghost-combinator-on-runtime-mod-setting-changed', function(event) --- @param event EventData.on_runtime_mod_setting_changed
    if event.setting == 'egladil-logistic-network-rectangle-size' then
        recalculate_rectangles_next_update()
    end
end)

commands.add_command('recalculate_network_rectangles',
    'Recalculate rectangles for logistic network construction areas.',
    function(command)
        recalculate_rectangles_next_update()
    end)

local function clear_network_rectangles()
    rendering.clear()

    local data = get_data()
    for _, network_data in pairs(data.network_map) do
        for _, rectangle_data in pairs(network_data.rectangle_data) do
            rectangle_data.debug_text = nil
        end
    end
end

commands.add_command('show_network_rectangles',
    'Show rectangles for logistic network construction areas.',
    function(command)
        local data = get_data()

        clear_network_rectangles()

        for network_id, network_data in pairs(data.network_map) do
            local rectangles = network_data.rectangles
            if not rectangles then
                goto continue
            end

            ensure_rectangle_data_count(network_data.rectangle_data, #rectangles, #rectangles)

            for index,rectangle in ipairs(rectangles) do
                local rectangle_data = network_data.rectangle_data[index]

                rendering.draw_rectangle{
                    color = color.from_hash({rectangle.x1, rectangle.y1, rectangle.x2, rectangle.y2}, 0.75),
                    filled = true,
                    left_top = {x=rectangle.x1, y=rectangle.y1},
                    right_bottom = {x=rectangle.x2, y=rectangle.y2},
                    surface = network_data.surface,
                    render_mode = 'chart',
                }
                rendering.draw_rectangle{
                    color = color.from_hash(network_id),
                    left_top = {x=rectangle.x1, y=rectangle.y1},
                    right_bottom = {x=rectangle.x2, y=rectangle.y2},
                    surface = network_data.surface,
                    render_mode = 'chart',
                }

                rectangle_data.debug_text = rendering.draw_text{
                    text = format_debug_text(network_id, index, #rectangle_data.ghost_ids),
                    color = {r=1,g=1,b=1},
                    target = {x=rectangle.x1, y=rectangle.y1},
                    surface = network_data.surface,
                    render_mode = 'chart',
                    scale = 8,
                }

            end

            ::continue::
        end
    end)

commands.add_command('hide_network_rectangles',
    'Hide rectangles for logistic network construction areas.',
    function(command)
        clear_network_rectangles()
    end)

---@type CombinatorInfo
return {
    name = combinator_name,
    update=update_combinator,
    on_tick=on_tick,
    on_window_opened=on_window_opened,
    update_window=update_window,
}
