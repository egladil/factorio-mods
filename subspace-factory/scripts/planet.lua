
local planet = {}

--- Call tables are used for remote interfaces
--- @class PlanetorioRemoteCall
--- @field remote_interface string
--- @field remote_name string

--- @class PlanetorioTemplate
--- @field key string
--- @field name string
--- @field zone integer
--- @field rng integer
--- @field desc string
--- @field modifiers table
--- @field gen? MapGenSettings
--- @field nauvis_multiply? boolean -- Set to false to disable inheriting initial map settings resource settings.
--- @field flags Array<string> -- Planets that have any flags that the next planet has will not be rolled in simple rolls. {"rest","nowater","biter"} currently.
--- @field biome boolean -- Flag whether this planet is a biome or not. Biomes are intended to be merged together. Set to false for simple planet.
--- @field biomes table -- Templates that this planet will copy modifiers from
--- @field tick_speed? integer -- =(60*60*minutes) -- runs the tick calls every X ticks
--- @field tick_offset integer -- = tick%60==offset -- so things dont tick perfectly aligned
--- @field required_controls? Array<string> -- {"iron-ore"} -- Mod compatability: This planet REQUIRES a certain autoplace_control.
--- @field required_tiles? Array<string> -- {"grass-1"} -- Mod compatability: This planet REQUIRES a certain autoplace_setting.tile
--- @field required_ents? Array<string> -- {"enemy-base"} -- Mod compatability: This planet REQUIRES a certain autoplace_setting.entity
--- @field required_decor? Array<string>, -- {"shrub-x"} -- Mod compatability: This planet REQUIRES a certain autoplace_setting.decorative
--- @field on_built_entity? function
--- @field on_robot_built_entity? function
--- @field script_raised_built? function
--- @field script_raised_revive? function
--- @field on_chunk_generated? function
--- @field on_chunk_deleted? function
--- @field on_entity_died? function
--- @field on_tick? function
--- @field fgen_call? PlanetorioRemoteCall -- Final function calls on map_gen_settings, behaving similar to a modifier function but planet specific.
--- @field spawn_call? PlanetorioRemoteCall -- Function calls after surface is created.
--- @field warpout_call? PlanetorioRemoteCall -- Function called upon warpout of this planet event{oldsurface=surface,oldplanet=planet_table,newsurface=surface,newplanet=planet_table}
--- @field postwarpout_call? PlanetorioRemoteCall -- Function called upon warpout of this planet event{oldsurface=surface,oldplanet=planet_table,newsurface=surface,newplanet=planet_table}

--- @class PlanetorioCreateResult
--- @field surface LuaSurface
--- @field planet PlanetorioTemplate
--- @field force? LuaForce

--- @class PlanetData
--- @field name string
--- @field surface LuaSurface
--- @field creation_time integer
--- @field template string
--- @field custom_template? PlanetorioTemplate
--- @field incoming_rifts Array<string>

--- @class PlanetTemplateData
--- @field planets Array<string>
--- @field template? PlanetorioTemplate
--- @field incoming_rifts Array<string>

--- @return {[string]: PlanetData}
function planet.get_existing_planets()
    global.planets = global.planets or {}
    return global.planets
end

--- @return {[string]: PlanetTemplateData}
local function get_planets_templates()
    global.planet_templates = global.planet_templates or {}
    return global.planet_templates
end

--- @return Array<string>
function planet.get_template_keys()
    local planet_templates = get_planets_templates()

    local result = {}

    -- Registered surfaces counts as their own template
    for k, v in pairs(planet_templates) do
        if not v.template then
            table.insert(result, k)
        end
    end

    for k, v in pairs(planetorio.GetTemplates()) do
        table.insert(result, k)
    end

    return result
end

function planet.get_next_planet_name()
    global.planet_counter = global.planet_counter or 0
    local name = 'subspace_planet_' .. global.planet_counter
    global.planet_counter = global.planet_counter + 1
    return name
end

--- @param template_key string
--- @return PlanetTemplateData?
function planet.get_template(template_key)
    local planet_templates = get_planets_templates()

    --- @type PlanetTemplateData
    local template = planet_templates[template_key]
    if template then
        return template
    end

    local planetorio_template = planetorio.GetTemplate(template_key)
    if not planetorio_template then
        return nil
    end

    template = {
        planets = {},
        template = planetorio_template,
        incoming_rifts = {},
    }

    planet_templates[template_key] = template

    return template
end

--- @param surface LuaSurface|string|number
function planet.get_surface_name(surface)
    if type(surface) == "string" then
        return surface
    elseif type(surface) == "number" then
        return game.surfaces[surface].name
    else
        return surface.name
    end
end

--- @param surface LuaSurface|string|number
function planet.get_by_surface(surface)
    local planets = planet.get_existing_planets()
    local name = planet.get_surface_name(surface)
    return planets[name]
end

--- @param template_key string
function planet.get_count_by_template(template_key)
    local planet_templates = get_planets_templates()

    local template = planet_templates[template_key]
    if not template then
        return 0
    end
    
    return table.size(template.planets)
end

--- @param template_key string
--- @return Array<string>
function planet.get_names_by_template(template_key)
    local planet_templates = get_planets_templates()

    local template = planet_templates[template_key]
    if not template then
        return {}
    end
    
    return table.array_copy(template.planets)
end

--- @param surface LuaSurface
--- @param template_key? string
function planet.register(surface, template_key)
    local planets = planet.get_existing_planets()
    local planet_templates = get_planets_templates()

    template_key = template_key or surface.name

    local data = planets[surface.name] or {}
    data.name = surface.name
    data.surface = surface
    data.creation_time = data.creation_time or game.tick
    data.template = template_key
    data.incoming_rifts = data.incoming_rifts or {}

    local template = planet.get_template(template_key)
    if template then
        table.insert(template.planets, surface)
    else
        template = {
            planets = {surface.name},
            incoming_rifts = {},
        }
        planet_templates[template_key] = template
    end
    
    global.planets[surface.name] = data

    log('Registered surface ' .. surface.name .. ' with template ' .. template_key)

    return data
end

--- @param name string
function planet.unregister(name)
    local planets = planet.get_existing_planets()
    local planet_templates = get_planets_templates()

    local planet = planets[name]
    if not planet then
        return
    end

    planets[name] = nil

    local template = planet_templates[planet.template]
    if template then
        for i=#template.planets,1,-1 do
            if template.planets[i] == name then
                table.remove(template.planets, i)
            end
        end
    end
    
    log('Unregistered surface ' .. name .. ' with template ' .. (planet.template or 'nil'))
end

--- @param template string|PlanetorioTemplate
--- @param seed integer
local function copy_template_with_seed(template, seed)
    local result = template
    
    if type(template) == 'string' then
        local planet_template = planet.get_template(template)
        if planet_template then
            local planetorio_template = planet_template.template
            if planetorio_template then
                result = table.deep_copy(planetorio_template)
                result.gen = result.gen or {}
                result.gen.seed = seed
            end
        end
    else
        result = table.deep_copy(template)
        result.gen = result.gen or {}
        result.gen.seed = seed
    end

    return result
end

--- @param template string|PlanetorioTemplate
--- @param name string|nil
--- @param seed? integer
function planet.create(template, name, seed)
    local planet_templates = get_planets_templates()

    if not name then
        name = planet.get_next_planet_name()
    end

    local actual_template = template
    if seed then
        actual_template = copy_template_with_seed(actual_template, seed)
    end

    local new_planet
    local template_key
    local custom_template
    if type(actual_template) == 'string' then
        new_planet = remote.call('planetorio', 'FromTemplate', name, actual_template)
        template_key = actual_template
    else
        new_planet = remote.call('planetorio', 'SimplePlanet', name, actual_template)
        template_key = actual_template.key or name
        custom_template = template -- Unseeded template
    end
    --- @cast new_planet PlanetorioCreateResult
    --- @cast template_key string

    local surface = new_planet.surface
    template = new_planet.planet

    local data = planet.register(surface, template_key)
    data.template = template_key
    data.creation_time = game.tick -- Always update

    if custom_template then
        data.custom_template = custom_template

        local template_data = planet.get_template(template_key)
        template_data.template = custom_template
    end

    return data
end

--- @param name string
function planet.on_pre_surface_deleted(name)
    log('planet.on_pre_surface_deleted(' .. name ..')')

    planet.unregister(name)
end

--- @param old_name string
--- @param new_name string
function planet.on_surface_renamed(old_name, new_name)
    log('planet.on_surface_renamed(' .. old_name .. ', ' .. new_name .. ')')

    global.planets = global.planets or {}
    global.planets_by_template = global.planets_by_template or {}

    local data = global.planets[old_name]
    if not data then
        return
    end

    global.planets[old_name] = nil
    global.planets[new_name] = data

    if data.template and data.template.key then
        global.planets_by_template[data.template.key] = global.planets_by_template[data.template.key] or {}
        local by_template = global.planets_by_template[data.template.key]
        
        by_template[old_name] = nil
        by_template[new_name] = new_name
    end
end

return planet
