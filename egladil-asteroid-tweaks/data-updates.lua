table = require('__egladil-lib__.lib.table')
data_util = require('__egladil-lib__.lib.data-util')
prototype_util = require('__flib__.prototypes')
position = require('__flib__.position')
localisation = require('__egladil-lib__.lib.localisation')
color_util = require('__egladil-lib__.lib.color')
meld = require('meld')


local crusher = data.raw['assembling-machine']['crusher']
local crusher2 = data.raw['assembling-machine']['crusher-2']
if crusher and crusher.fluid_boxes and crusher2 and not crusher2.fluid_boxes then
    crusher2.fluid_boxes = table.deep_copy(crusher.fluid_boxes)
end


local to_move = {
    {type='space-connection', name = 'asteroid-belt-inner-edge-asteroid-belt-outer-edge', subgroup = 'planet-connections'},
    {type='space-location', name = 'asteroid-belt-inner-edge', subgroup = 'planets'},
    {type='space-location', name = 'asteroid-belt-outer-edge', subgroup = 'planets'},
}

for _,info in pairs(to_move) do
    local prototype = data.raw[info.type][info.name]
    if prototype and not prototype.subgroup then
        prototype.subgroup = info.subgroup
    end
end


local source_asteroid_types = {'metallic', 'carbonic', 'oxide'}
local source_factor = 0.5
local asteroid_sizes = {'chunk', 'small', 'medium', 'big', 'huge'}
local asteroid_types = {'metallic', 'carbonic', 'oxide', 'anorthite', 'scrap', 'rock', 'uranium' ,'chemical', 'organic', 'petrified'} -- no 'promethium'
local space_connections = {'solar-system-edge-shattered-planet', 'asteroid-belt-inner-edge-asteroid-belt-outer-edge'}
local space_locations = {'shattered-planet'} --{'solar-system-edge', 'shattered-planet', 'asteroid-belt-inner-edge', 'asteroid-belt-outer-edge'}

--- @param size string
--- @param type string
local function get_asteroid_info(size, type)
    --- @type (AsteroidChunkPrototype|AsteroidPrototype)?
    local raw
    local spawn_type
    if size == 'chunk' then
        raw = data.raw['asteroid-chunk'][type .. '-asteroid-chunk'] or data.raw['asteroid-chunk'][type .. '-chunk']
        spawn_type = 'asteroid-chunk'
    else
        raw = data.raw['asteroid'][size .. '-' .. type .. '-asteroid']
        spawn_type = 'entity'
    end

    if raw then
        return {name = raw.name, type = spawn_type, prototype = raw}
    end
    return nil
end


--- @param asteroid_spawn_definitions SpaceConnectionAsteroidSpawnDefinition[]
local function has_asteroid_type(info, asteroid_spawn_definitions)
    for _,definition in pairs(asteroid_spawn_definitions) do
        if definition.asteroid == info.name then
            return true
        elseif definition[1] == info.name then
            return true
        end
    end

    return false
end

--- @param definition SpaceConnectionAsteroidSpawnDefinition.struct|SpaceLocationAsteroidSpawnDefinition
local function get_average_value(definition)
    if definition.probability then
        return definition.probability
    elseif definition.spawn_points then
        local sum = 0.0
        local prev_probability = 0.0
        local prev_distance = 0.0

        for _, point in pairs(definition.spawn_points) do
            local average = (point.probability + prev_probability) / 2
            local delta = point.distance - prev_distance
            sum = sum + average * delta
            prev_probability = point.probability
            prev_distance = point.distance
        end

        if prev_distance < 1.0 then
            local average = (0.0 + prev_probability) / 2
            local delta = 1.0 - prev_distance
            sum = sum + average * delta
        end

        return sum
    end

    return 0
end

--- @param asteroid_spawn_definitions (SpaceConnectionAsteroidSpawnDefinition[])|(SpaceLocationAsteroidSpawnDefinition[])
--- @return (SpaceConnectionAsteroidSpawnDefinition.struct?)|(SpaceLocationAsteroidSpawnDefinition?)
local function find_source_asteroid(size, asteroid_spawn_definitions)
    --- @type (SpaceConnectionAsteroidSpawnDefinition.struct[])|(SpaceLocationAsteroidSpawnDefinition[])
    local relevant = {}

    for _,type in pairs(source_asteroid_types) do
        local info = get_asteroid_info(size, type)
        if info then
            for _,definition in pairs(asteroid_spawn_definitions) do
                if definition.asteroid == info.name then
                    table.insert(relevant, definition)
                elseif definition[1] == info.name then
                    table.insert(relevant, {asteroid = definition[1], spawn_points=definition[2]})
                end
            end
        end
    end
    
    --- @type (SpaceConnectionAsteroidSpawnDefinition.struct?)|(SpaceLocationAsteroidSpawnDefinition?)
    local best
    local best_value = 0.0
    for _,definition in pairs(relevant) do
        local value = get_average_value(definition)
        if value > best_value then
            best = definition
            best_value = value
        end
    end

    return best
end

--- @param prototype SpaceConnectionPrototype|SpaceLocationPrototype
local function add_definitions(prototype)
    if not prototype.asteroid_spawn_definitions then
        return
    end
    
    --- @type (SpaceConnectionAsteroidSpawnDefinition.struct|SpaceLocationAsteroidSpawnDefinition)[]
    local new_definitions = {}

    for _,size in pairs(asteroid_sizes) do
        local source = find_source_asteroid(size, prototype.asteroid_spawn_definitions)
        if source then
            for _,type in pairs(asteroid_types) do
                local info = get_asteroid_info(size, type)
                if info and not has_asteroid_type(info, prototype.asteroid_spawn_definitions) then
                    table.insert(new_definitions, table.deep_merge({
                        table.deep_copy(source),
                        {
                            type = info.type,
                            asteroid = info.name,
                        },
                    }))
                end
            end
        end
    end

    if #new_definitions == 0 then
        return
    end

    log('Updating ' .. prototype.name)
    for _,definition in pairs(new_definitions) do
        if definition.spawn_points then
            for _,point in pairs(definition.spawn_points) do
                point.probability = point.probability * source_factor
            end
        else
            definition.probability = definition.probability * source_factor
        end

        log(serpent.line(definition))
        table.insert(prototype.asteroid_spawn_definitions, definition)
    end
end

for _,name in pairs(space_connections) do
    local connection = data.raw['space-connection'][name]
    if connection then
        add_definitions(connection)
    end
end

for _,name in pairs(space_locations) do
    local location = data.raw['space-location'][name]
    if location then
        add_definitions(location)
    end
end
