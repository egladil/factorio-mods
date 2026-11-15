-- fires on player join (multiplayer)
script.on_event(defines.events.on_player_created, function(event)
	local player = game.players[event.player_index]
	if not player.character == nil then
		on_player_creation(player)
	end
end)

-- fires on the end of the cutscene (singleplayer)
script.on_event(defines.events.on_cutscene_cancelled, function(event)
	local player = game.players[event.player_index]
	on_player_creation(player)
end)

function on_player_creation(player)
	local kit = {
		{ "iron-plate",                      400 },
		{ "copper-plate",                    400 },
		{ "electronic-circuit",              400 },
		{ "advanced-circuit",                400 },
		{ "processing-unit",                 200 },
		{ "steel-plate",                     400 },
		{ "plastic-bar",                     200 },
		{ "steel-chest",                     50 },
		{ "logistic-chest-passive-provider", 100 },
		{ "logistic-chest-active-provider",  50 },
		{ "logistic-chest-storage",          50 },
		{ "logistic-chest-buffer",           50 },
		{ "logistic-chest-requester",        100 },
		{ "electric-mining-drill",           100 },
		{ "assembling-machine-1",            100 },
		--{"rocket-silo", 1},
		--{"satellite", 1},
		--{"assembling-machine-3", 50},
		--{"electric-furnace", 50},
		--{"se-rocket-landing-pad", 2},
		--{"se-rocket-launch-pad", 2},
		--{"se-space-solar-panel", 200},
		--{"se-space-accumulator", 50},
		--{"se-thruster-suit", 1},
		--{"se-lifesupport-canister", 50},
		--{"se-space-capsule", 2},
		--{"se-cargo-rocket-section-packed", 20},
		--{"se-fuel-refinery", 10},
		--{"se-pylon-construction-radar", 50},
		--{"se-pylon-construction", 50},
		--{"se-space-assembling-machine", 50},
		--{"se-space-manufactory", 10},
		--{"se-lifesupport-facility", 10},
		{ "roboport",                        10 },
		{ "construction-robot",              200 },
		{ "logistic-robot",                  200 },
		{ "fast-inserter",                   100 },
		--{"rocket-control-unit", 300},
		--{"low-density-structure", 300},
		--{"se-heat-shielding", 300},
		--{"express-splitter", 50},
		--{"express-underground-belt", 50},
		--{"express-transport-belt", 500},
		--{"rocket-fuel", 1000},
		{ "concrete",                        2000 }
	}

	local techs = { "ore-radar", "bob-boiler-2", "bob-steam-engine-2", "angels-hidden-ghosting", "reverse-factory-1",
		"reverse-factory-2", "reverse-factory-3", "basic-automation", "automation", "automation-2",
		"electronics-machine-1", "near-inserters", "electronics", "rp-capacitors", "advanced-electronics",
		"circuit-network", "circuit-network-2", "useful-combinators", "woc-combinator", "SNTD-nixie-tubes-1",
		"SNTD-nixie-tubes-2", "signal-diodes", "long-inserters-1", "explosives", "basic-transport-belt-beltbox",
		"logistics-0", "deadlock-stacking-1", "logistics", "optics", "ad-anti-dark", "laser", "solar-energy",
		"power-combinator", "gun-turret", "bob-turrets-2", "stone-wall", "reinforced-wall", "gate", "engine",
		"angels-ghosting-angels-construction-robots", "electric-engine", "lubricant", "battery",
		"angels-advanced-chemistry-1", "angels-alien-artifact", "angels-coal-processing", "angels-copper-smelting-1",
		"angels-flare-stack", "angels-fluid-control", "angels-iron-smelting-1", "angels-ironworks-1",
		"angels-lead-smelting-1", "angels-metallurgy-1", "angels-metallurgy-2", "angels-nitrogen-processing-1",
		"angels-oil-processing", "angels-silver-smelting-1", "angels-steel-smelting-1", "angels-sulfur-processing-1",
		"angels-tin-smelting-1", "basic-chemistry", "basic-chemistry-2", "basic-chemistry-3", "bio-processing-brown",
		"gas-processing", "logistic-science-pack", "oil-gas-extraction", "ore-crushing", "ore-floatation", "plastic-1",
		"steam-cracking-1", "steel-processing", "water-treatment", "water-treatment-2", "advanced-material-processing",
		"steel-axe", "concrete", "dect-concrete-paint", "electric-energy-distribution-1", "rp-capacitor-banks",
		"robotics", "angels-ghosting-construction-robots", "logistic-robotics", "early-worker-robots-speed",
		"early-worker-robots-storage", "worker-robots-speed-1", "mining-productivity-1", "toolbelt", "basic-vehicles",
		"research-speed-1", "inserter-stack-size-bonus-1", "fluid-handling", "large-storage-tank", "minibuffer",
		"steel-storage-tank", "bob-drills-1", "ei_tank_1", "ei_tank_2", "ei_tank_3", "kr-steel-fluid-tanks",
		"bob-area-drills-1", "fluid-barrel-processing", "plastics", "military", "military-2", "radars-1", "radars-2",
		"flammables", "cliff-explosives", "flow_control_valves_tech", "enable-logistics-tab" }

	-- Add items
	for k, v in pairs(kit) do
		player.insert { name = v[1], count = v[2] }
	end
	
	-- Add tech
	for _, v in ipairs(techs) do
		local tech = player.force.technologies[v]
		if tech then
			tech.researched = true
		end
	end
end
