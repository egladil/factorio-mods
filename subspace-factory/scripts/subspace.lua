local subspace = {}

function subspace.get_surface_name()
    return 'subspace-factory-main'
end

function subspace.is_subspace(surface)
    return surface.name == subspace.get_surface_name()
end

-- @param surface LuaSurface
local function init_surface(surface)
    surface.freeze_daytime = true
    surface.daytime = 0.5

    if remote.interfaces["dangOreus"] then
        pcall(remote.call, "dangOreus", "toggle", surface.name)
    end

    if remote.interfaces["AbandonedRuins"] then
        pcall(remote.call, "AbandonedRuins", "exclude_surface", surface.name)
    end
end

function subspace.get_or_create_surface()
    local name = subspace.get_surface_name()
    local surface = game.get_surface(name)
    if surface then
        return surface
    end

    local rift_control = game.default_map_gen_settings.autoplace_controls['subspace-rift']
    rift_control = rift_control and table.deep_copy(rift_control) or {
        frequency = 1,
        richness = 1,
        size = 1,
    }

    local settings = {
        seed = game.default_map_gen_settings.seed,
        default_enable_all_autoplace_controls = false,
        cliff_settings = { cliff_elevation_0 = 1024, richness = 0 },
        autoplace_controls = {},
        autoplace_settings = {
            tile = {
                treat_missing_as_default = false,
                settings = {
                    ['subspace-factory-floor'] = {
                        frequency = 1,
                        richness = 1,
                        size = 1,
                    },
                },
            },
            entity = {
                treat_missing_as_default = false,
            },
            decorative = {
                treat_missing_as_default = false,
            },
        },
    }

    if remote.interfaces["RSO"] then
        pcall(remote.call, "RSO", "ignoreSurface", name)
    end

    surface = game.create_surface(name, settings)
    init_surface(surface)

    return surface
end

function subspace.on_init()
    log('subspace.on_init()')

    -- Ensure surface exists
    local surface = subspace.get_or_create_surface()

    local freeplay = remote.interfaces["freeplay"]
    if freeplay then -- Disable freeplay popup-message
        if freeplay["set_skip_intro"] then remote.call("freeplay", "set_skip_intro", true) end
        if freeplay["set_disable_crashsite"] then remote.call("freeplay", "set_disable_crashsite", true) end
    end
end

--- @param player LuaPlayer
function subspace.on_player_created(player)
    log('subspace.on_player_created(' .. (player and player.name or 'nil') .. ')')

    local old_surface = player.surface

    local surface = subspace.get_or_create_surface()

    local target_pos = { 0, 0 }
    local pos = surface.find_non_colliding_position(player.character.name, target_pos, 64, 1) or target_pos

    player.teleport(pos, surface)

    -- Handle freeplay initial charting
    if player.index == 1 and old_surface and old_surface == game.surfaces.nauvis then
        player.force.clear_chart(old_surface)
    end
end

--- @param player LuaPlayer
function subspace.on_player_respawned(player)
    log('subspace.on_player_respawned(' .. (player and player.name or 'nil') .. ')')

    local surface = subspace.get_or_create_surface()

    local target_pos = { 0, 0 }
    local pos = surface.find_non_colliding_position(player.character.name, target_pos, 64, 1) or target_pos

    player.teleport(pos, surface)
end

--- @param event EventData.on_chunk_generated
function subspace.on_chunk_generated(event)
    local surface = event.surface
    if not surface or surface.name ~= subspace.get_surface_name() then
        return
    end

    local random_generator = random.seeded_generator(rift.get_seed(event.position))
    if random_generator() >= 0.1 then -- 1 / (16 * 16) then
        return
    end

    rift.get_or_create_rift(surface, event.position)
end

return subspace
