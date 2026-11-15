table = require('__flib__/table')
position = require('__flib__/position')
gui = require('__flib__/gui-lite')

planetorio = require('lib/lib_planets')
hash = require('lib/hash')
math = require('lib/math')
random = require('lib/random')
update_spreader = require('lib/update_spreader')

planet = require('scripts.planet')
rift = require('scripts.rift')
subspace = require('scripts.subspace')

script.on_init(function()
    global.base_seed = global.base_seed or math.random(1, 0x7fffffff)

    planetorio.lua()
    subspace.on_init()

    local nauvis = game.surfaces.nauvis
    if nauvis then
        planet.register(nauvis)
    end
end)

script.on_load(function()
    rift.on_load()
end)

script.on_event(defines.events.on_tick, function(event)
    update_spreader.on_tick()
end)

script.on_event(defines.events.on_surface_deleted, function(event) --- @param event EventData.on_surface_deleted
    planet.on_surface_deleted()
end)

script.on_event(defines.events.on_surface_renamed, function(event) --- @param event EventData.on_surface_renamed
    planet.on_surface_renamed(event.old_name, event.new_name)
end)

script.on_event(defines.events.on_player_created, function(event)
    local player = game.players[event.player_index]
    subspace.on_player_created(player)
end)

script.on_event(defines.events.on_player_respawned, function(event)
    local player = game.players[event.player_index]
    subspace.on_player_respawned(player)
end)

script.on_event({
    defines.events.on_built_entity,
    defines.events.on_entity_cloned,
    defines.events.on_robot_built_entity,
    defines.events.script_raised_built,
    defines.events.script_raised_revive,
}, function(event) --- @param event EventData.on_built_entity|EventData.on_entity_cloned|EventData.on_robot_built_entity|EventData.script_raised_built|EventData.script_raised_revive
    local entity = event.entity or event.created_entity or event.destination
    if not entity or not entity.valid then
        return
    end

    rift.on_built(entity)
end)

script.on_event({
    defines.events.on_player_mined_entity,
    defines.events.on_robot_mined_entity,
    defines.events.on_entity_died,
    defines.events.script_raised_destroy,
}, function(event) --- @param event EventData.on_player_mined_entity|EventData.on_robot_mined_entity|EventData.on_entity_died|EventData.script_raised_destroy
    local entity = event.entity
    if not entity or not entity.valid then
        return
    end

    --composite_entity.on_removed(entity)
end)

script.on_event(defines.events.on_chunk_generated, function(event) --- @param event EventData.on_chunk_generated
    subspace.on_chunk_generated(event)
    rift.on_chunk_generated(event)
end)

script.on_event(defines.events.on_gui_opened, function(event)
    rift.on_gui_opened(event)
end)
