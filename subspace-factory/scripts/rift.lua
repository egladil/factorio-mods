local rift = {}

local rift_update_rate = 10 * 60
local rift_flow_average_period = 60 * 60

--- @class RiftTachyonFlow
--- @field products_finished integer
--- @field last_update integer
--- @field average_flow number

--- @class RiftData
--- @field id string
--- @field entrance LuaEntity
--- @field seed integer
--- @field target_template? PlanetorioTemplate|string
--- @field target_surface? LuaSurface
--- @field target_position? MapPosition
--- @field entrance_gate? LuaEntity
--- @field update_id? integer
--- @field tachyon_flow? RiftTachyonFlow
--- @field exit_spawned? boolean

--- @class RiftSpawnChunkRequest
--- @field rift_id string
--- @field entrance LuaEntity
--- @field surface LuaSurface
--- @field chunk ChunkPosition

--- @return {[LuaEntity]: RiftData}
local function get_rifts()
    global.rifts = global.rifts or {}
    return global.rifts
end

--- @param entity LuaEntity
local function get_rift_id(entity)
    return entity.position.x .. '_' .. entity.position.y
end

--- @param from_rift LuaEntity|string
--- @return RiftData|nil
function rift.get_rift_data(from_rift)
    local rifts = get_rifts()
    if type(from_rift) == "string" then
        return rifts[from_rift]
    else
        return rifts[get_rift_id(from_rift)]
    end
end

--- @param surface LuaSurface
--- @param chunk_pos ChunkPosition
function rift.get_rift_data_for_chunk(surface, chunk_pos)
    local chunk_start_pos = position.from_chunk(chunk_pos)
    local chunk_end_pos = position.add(chunk_start_pos, { 32, 32 })

    local existing_rifts = surface.find_entities_filtered {
        area = { chunk_start_pos, chunk_end_pos },
        name = 'subspace-rift',
        limit = 1,
    }

    if not existing_rifts or #existing_rifts == 0 then
        return nil
    end

    return rift.get_rift_data(existing_rifts[1])
end

--- @param surface string|number|LuaSurface
--- @return Array<RiftSpawnChunkRequest>
local function get_rift_spawn_requests(surface)
    global.rift_spawn_requests = global.rift_spawn_requests or {}
    local name = planet.get_surface_name(surface)
    return global.rift_spawn_requests[name]
end

--- @param request RiftSpawnChunkRequest
local function add_rift_spawn_request(request)
    global.rift_spawn_requests = global.rift_spawn_requests or {}
    local name = planet.get_surface_name(request.surface)
    global.rift_spawn_requests[name] = global.rift_spawn_requests[name] or {}
    table.insert(global.rift_spawn_requests[name], request)
end

--- @return Array<WeightAndValue>
local function build_target_template_weights()
    local result = {}

    for _, key in ipairs(planet.get_template_keys()) do
        --local count = planet.get_count_by_template(key)
        local weight = 1 -- 1 / (1 + count)
        table.insert(result, { weight = weight, value = key })
    end

    return result
end

--- @param existing_surface_names Array<string>
--- @return Array<WeightAndValue>
local function build_target_surface_weights(existing_surface_names)
    local existing_surfaces = {}
    for _, name in ipairs(existing_surface_names) do
        local surface = game.surfaces[name]
        if surface and surface.valid then
            table.insert(existing_surfaces, surface)
        end
    end

    local result = {}

    for _, surface in ipairs(existing_surfaces) do
        table.insert(result, { weight = 1, value = surface })
    end

    table.insert(result, { weight = 0.05, value = nil})

    return result
end

--- @param chunk_pos ChunkPosition
--- @param variant integer|nil
function rift.get_seed(chunk_pos, variant)
    local data = {
        global.base_seed or 0,
        chunk_pos.x or chunk_pos[1] or 0,
        chunk_pos.y or chunk_pos[2] or 0,
        variant or 0,
    }
    return hash.fnv1a(data)
end

--- @param planet_rift_count integer
--- @param size integer
local function get_max_size(planet_rift_count, size)
    local max = 32 ^ planet_rift_count          -- Increase max distance exponentially for each rift

    max = math.max(max, 5 * 32)                 -- But never less than 5 chunks

    local half_size_ish = math.floor(size / 2 * 0.9)
    max = math.min(max, half_size_ish)          -- Stay within bounds

    return max
end

--- @param rift_data RiftData
local function add_rift_references(rift_data)
    if rift_data.target_surface then
        local planet_data = planet.get_by_surface(rift_data.target_surface)
        if planet_data then
            if not table.find(planet_data.incoming_rifts, rift_data.id) then
                table.insert(planet_data.incoming_rifts, rift_data.id)
            end

            local template_data = planet.get_template(planet_data.template)
            if template_data then                
                if not table.find(template_data.incoming_rifts, rift_data.id) then
                    table.insert(template_data.incoming_rifts, rift_data.id)
                end
            end
        end
    end

    if rift_data.target_template then
        local template_key = type(rift_data.target_template) == 'string' and rift_data.target_template or rift_data.target_template.key
        if template_key then
            --- @cast template_key string
            local template_data = planet.get_template(template_key)
            if template_data then                
                if not table.find(template_data.incoming_rifts, rift_data.id) then
                    table.insert(template_data.incoming_rifts, rift_data.id)
                end
            end
        end
    end
end

--- @param surface LuaSurface
--- @param chunk_pos ChunkPosition
--- @param target_template? PlanetorioTemplate|string
--- @param target_surface? LuaSurface
--- @param target_position? MapPosition
function rift.get_or_create_rift(surface, chunk_pos, target_template, target_surface, target_position)
    log('rift.get_or_create_rift(' .. surface.name .. ', ' .. serpent.line(chunk_pos) .. ')')

    local data = rift.get_rift_data_for_chunk(surface, chunk_pos)
    if data then
        return data
    end

    local rift_pos = position.add(position.from_chunk(chunk_pos), {
        x = math.random(3, 27),
        y = math.random(3, 27),
    })

    local new_rift = surface.create_entity {
        name = 'subspace-rift',
        position = rift_pos,
        amount = 100,
    }
    if not new_rift then
        return nil
    end

    if not target_template and not target_surface then
        local target_weights = build_target_template_weights()
        local random_generator = random.seeded_generator(rift.get_seed(chunk_pos, 1))
        target_template = random.weighted_in_list(target_weights, random_generator)
    end

    --- @type RiftData
    data = {
        id = get_rift_id(new_rift),
        entrance = new_rift,
        seed = rift.get_seed(chunk_pos, 2), -- Don't use same seed as for selecting surface
    }

    data.target_surface = target_surface
    data.target_template = target_template
    data.target_position = target_position

    local rifts = get_rifts()
    rifts[data.id] = data

    add_rift_references(data)

    if data.target_surface then
        log('Spawned rift targeting surface ' .. data.target_surface.name)
    elseif type(data.target_template) == 'string' then
        log('Spawned rift targeting template ' .. data.target_template)
    else
        log('Spawned rift targeting template ' .. data.target_template.key)
    end

    return data
end

--- @param request RiftSpawnChunkRequest
local function spawn_exit_after_chunk_generation(request)
    log('rift.spawn_exit_after_chunk_generation(' ..
        request.rift_id .. ' -> ' .. request.surface.name .. ', ' .. serpent.line(request.chunk) .. ')')

    local rift_data = rift.get_rift_data(request.entrance)
    if not rift_data or not rift_data.entrance or not rift_data.entrance.valid then
        log('Could not spawn exit for rift: Invalid from_rift')
        return nil
    end

    local player = game.get_player(1)
    if player and player.force then
        player.force.chart(request.surface,
            { position.sub(rift_data.target_position, { 32, 32 }), position.add(rift_data.target_position, { 32, 32 }) })
        player.force.add_chart_tag(request.surface, {
            position = rift_data.target_position,
            text = '!!!RIFT: ' .. get_rift_id(rift_data.entrance) .. ' !!!'
        })
    end

    local tiles = {}
    for dx=-3,3 do
        for dy=-3,3 do
            if (dx+dy) % 2 == 0 then
                local tile_pos = position.add(rift_data.target_position, {dx, dy})
                table.insert(tiles, {position = tile_pos, name = 'subspace-factory-exit'})
                --- @cast tile_pos TilePosition
            end
        end
    end
    request.surface.set_tiles(tiles)

    request.surface.create_entity{
        name = 'atomic-rocket',
        position = rift_data.target_position,
        target = rift_data.target_position,
        speed = 0.1,
        force = rift_data.entrance_gate and rift_data.entrance_gate.force or nil,
      }
end

--- @param template PlanetorioTemplate|string
--- @param seed integer
local function get_or_create_planet_surface(template, seed)
    local template_key = type(template) == string and template or template.key
    if not template_key then
        local planet_data = planet.create(template, nil, seed)
        return planet_data and planet_data.surface or nil
    end

    --- @cast template_key string
    local template_data = planet.get_template(template_key)
    if template_data then
        local target_weights = build_target_surface_weights(template_data.planets)
        local random_generator = game.create_random_generator(seed)
        local surface = random.weighted_in_list(target_weights, random_generator)
        if surface then
            return surface
        end
    end

    local planet_data = planet.create(template, nil, seed)
    return planet_data and planet_data.surface or nil
end

--- @param from_rift RiftData|LuaEntity|string
function rift.spawn_exit(from_rift)
    local rift_data
    if from_rift.type then
        --- @cast from_rift LuaEntity
        log('rift.spawn_exit(' .. get_rift_id(from_rift) .. ')')
        rift_data = rift.get_rift_data(from_rift)
    elseif type(from_rift) == 'string' then
        rift_data = rift.get_rift_data(from_rift)
    else
        --- @cast from_rift RiftData
        log('rift.spawn_exit(' .. from_rift.id .. ')')
        rift_data = rift.get_rift_data(from_rift.id)
    end

    if not rift_data or not rift_data.id or not rift_data.entrance or not rift_data.entrance.valid then
        log('Could not spawn exit for rift: invalid from_rift')
        return nil
    end
    
    if rift_data.exit_spawned then
        return rift_data
    end
    
    log('Spawning rift exit for rift ' .. rift_data.id)

    local surface = rift_data.target_surface
    if not surface or not surface.valid then
        if not rift_data.target_template then
            log('Could not spawn exit for rift ' .. rift_data.id .. ': surface is invalid and template is unknown')
            return nil
        end

        surface = get_or_create_planet_surface(rift_data.target_template, hash.add32(rift_data.seed, 1))
        if not surface then
            log('Could not spawn exit for rift ' .. rift_data.id .. ': could not create surface')
            return nil
        end

        rift_data.target_surface = surface
    end

    if not rift_data.target_position then
        local planet_data = planet.get_by_surface(surface)
        local planet_rift_count = planet_data and #planet_data.incoming_rifts or 0

        local random = game.create_random_generator(rift_data.seed)
        local max_x = get_max_size(planet_rift_count, surface.map_gen_settings.width)
        local max_y = get_max_size(planet_rift_count, surface.map_gen_settings.height)
        rift_data.target_position = {
            x = random(-max_x, max_x),
            y = random(-max_y, max_y),
        }
    end

    add_rift_references(rift_data)

    rift_data.exit_spawned = true

    --- @type RiftSpawnChunkRequest
    local request = {
        rift_id = rift_data.id,
        entrance = rift_data.entrance,
        surface = surface,
        chunk = position.to_chunk(rift_data.target_position),
    }

    if surface.is_chunk_generated(request.chunk) then
        spawn_exit_after_chunk_generation(request)
    else
        add_rift_spawn_request(request)
        surface.request_to_generate_chunks(rift_data.target_position, 1)
    end

    return rift_data
end

--- @param entrance_gate LuaEntity
--- @return RiftTachyonFlow
local function create_tachyon_flow_data(entrance_gate)
    return {
        products_finished = entrance_gate.products_finished,
        last_update = game.tick,
        average_flow = 0
    }
end

--- @param update_id integer
--- @param rift_id string
local function on_rift_update(update_id, rift_id)
    local data = rift.get_rift_data(rift_id)
    if not data then
        log('on_rift_update for non-existent rift')
        update_spreader.unregister(rift_update_rate, update_id)
        return
    end

    local entrance_gate = data.entrance_gate
    if not entrance_gate or not entrance_gate.valid then
        log('Entrance gate no longer valid, closing rift')
        update_spreader.unregister(rift_update_rate, update_id)
        data.entrance_gate = nil
        return
    end

    local flow = data.tachyon_flow or create_tachyon_flow_data(entrance_gate)
    data.tachyon_flow = flow

    local production_diff = entrance_gate.products_finished - flow.products_finished
    local time_diff = game.tick - flow.last_update
    local current_flow = production_diff / time_diff * 60 -- flow per second

    flow.products_finished = entrance_gate.products_finished
    flow.last_update = game.tick
    flow.average_flow = math.running_average(flow.average_flow, current_flow, time_diff, rift_flow_average_period)

    log('Rift ' .. rift_id .. ' diff: ' .. production_diff .. ' (' .. entrance_gate.products_finished .. ' total), time: ' .. time_diff .. ', flow: ' .. flow.average_flow)

    if flow.average_flow >= 1 and not data.exit_spawned then
        rift.spawn_exit(data)
    end
end

--- @param update_id integer
--- @param rift_id string
local function register_rift_update(update_id, rift_id)
    update_spreader.register(rift_update_rate, update_id, function()
        on_rift_update(update_id, rift_id)
    end)
end

--- @param rift_entrance LuaEntity
--- @param drill LuaEntity
function rift.setup_new_rift_gate(rift_entrance, drill)
    log('rift.setup_new_rift_gate(' .. get_rift_id(rift_entrance) .. ', ' .. drill.name .. ')')

    local data = rift.get_rift_data(rift_entrance)
    if not data then
        log('Could not set up rift gate: invalid rift_entrance')
        return nil
    end

    local surface = drill.surface
    local position = drill.position
    local direction = drill.direction
    local force = drill.force

    local furnace = surface.create_entity {
        name = 'subspace-rift-furnace',
        position = position,
        direction = direction,
        force = force,
        fast_replace = true,
    }

    if not furnace or not furnace.valid then
        log('Could not set up rift gate: failed to replace drill')
    end

    data.entrance_gate = furnace
    data.tachyon_flow = create_tachyon_flow_data(furnace)

    data.update_id = data.update_id or update_spreader.get_next_id()
    register_rift_update(data.update_id, data.id)

    return data
end

--- @param entity LuaEntity
function rift.find_rift_entrance(entity)
    return entity.surface.find_entity('subspace-rift', entity.position)
end

function rift.on_load()
    local rifts = get_rifts()
    for id, data in pairs(rifts) do
        if not data.update_id then
            goto continue
        end

        if data.entrance_gate then
            register_rift_update(data.update_id, data.id)
        end

        ::continue::
    end
end

--- @param event EventData.on_chunk_generated
function rift.on_chunk_generated(event)
    local active_requests = get_rift_spawn_requests(event.surface)
    if not active_requests then
        return
    end

    for i = #active_requests, 1, -1 do
        local request = active_requests[i]
        if position.eq(request.chunk, event.position) then
            spawn_exit_after_chunk_generation(request)
            table.remove(active_requests, i)
        end
    end
end

--- @param entity LuaEntity
function rift.on_built(entity)
    if entity.name == 'subspace-rift-drill' then
        local rift_entrance = rift.find_rift_entrance(entity)
        if rift_entrance then
            rift.setup_new_rift_gate(rift_entrance, entity)
        end
    end
end

--- @param event EventData.on_gui_opened
function rift.on_gui_opened(event)
    local entity = event.entity
    if not entity or not entity.valid then
        return
    end

    if entity.name == 'subspace-rift-furnace' then        
    end
end

return rift
