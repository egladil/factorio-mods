table = require('__egladil-lib__.lib.table')
position = require('__flib__.position')
bounding_box = require('__flib__.bounding-box')
direction = require('__flib__.direction')

hash = require('__egladil-lib__.lib.hash')
math = require('__egladil-lib__.lib.math')
order = require('__egladil-lib__.lib.order')
random = require('__egladil-lib__.lib.random')
event_manager = require('__egladil-lib__.lib.event_manager')
update_spreader = require('__egladil-lib__.lib.update_spreader')
composite_entities = require('__egladil-lib__.lib.composite_entities')
signal_utils = require('lib.signal-utils')
hidden_composite = require('lib.hidden-composite')
configuration = require('lib.configuration')

--- @alias AddedEvent
--- |EventData.on_built_entity
--- |EventData.on_entity_cloned
--- |EventData.on_robot_built_entity
--- |EventData.on_space_platform_built_entity
--- |EventData.script_raised_built
--- |EventData.script_raised_revive
--- 
--- @alias RemovedEvent
--- |EventData.on_player_mined_entity
--- |EventData.on_robot_mined_entity
--- |EventData.on_space_platform_mined_entity
--- |EventData.on_entity_died
--- |EventData.script_raised_destroy

require('scripts.robo-hub')

event_manager.register(defines.events.on_force_created, 'egladil-on-force-created', hidden_composite.on_force_created)
