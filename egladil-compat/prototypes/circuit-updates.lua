
if mods["SchallCircuitGroup"] then
	if data.raw['item-subgroup']['circuit-network-2'] then
		data.raw['item-subgroup']['circuit-network-2'].group = 'circuit'
	end
	
	data:extend{
		{
			type = "item-subgroup",
			name = "circuit-misc",
			group = "circuit",
			order = "z-a",
		},
		{
			type = "item-subgroup",
			name = "circuit-signs",
			group = "circuit",
			order = "z-b",
		},
	}
	
	local regroup = {
		['circuit-visual'] = {
			'7seg',
			'black-flip-dot',
			'switch-flip-dot',
			'flat-lamp1',
			'flat-lamp-circle',
			'flat-lamp-diagonal-1',
			'flat-lamp-diagonal-2',
			'flat-lamp-diagonal-3',
			'flat-lamp-diagonal-4',
			'flat-lamp-rounded-1',
			'flat-lamp-rounded-2',
			'flat-lamp-rounded-3',
			'flat-lamp-rounded-4',
			'flat-lamp-science',
			'flat-lamp-energy',
			'flat-lamp-fluid',
			'flat-lamp-ore',
			'flat-lamp-plate',
			'flat-lamp-ammo',
			'lamp-panel',
			'status-panel',
			'monochrom-display-row',
			'color-display-row',
			'cool-lamp',
			'big-lamp',
			'sun-lamp',
			'ad-area-light',
			'ad-solar-light',
			'ad-chunk-light',
			'ad-radar-light',
			'signal-lamp',
			'SNTD-old-nixie-tube',
			'SNTD-nixie-tube',
			'SNTD-nixie-tube-small',
			'hs_holo_sign',
			'flat-lamp',
			'flat-lamp-big',
			'signal-exporter',
		},
		['circuit-combinator'] = {
			'fcpu',
			'imposter-fcpu',
			'math-allInOne',
		},
		['circuit-combinator-constant'] = {
			'pushbutton',
			'large-combinator',
			'alphabet-combinator',
			'stacksizep-combinator',
			'stacksizem-combinator',
		},
		['circuit-input'] = {
			'pipe-meter',
			'global-combinator',
			'power-meter-usage-combinator',
			'blueprint_reader:blueprint-combinator',
			'capacity-combinator',
			'capacity-combinator-MK2',
			'heat-pipe-thermometer',
			'osha-container-combinator',
			'remote-switch',
			'ts-constant-combinator',
			'ucc-constant-combinator',
			'location-combinator',
			'bonus-combinator',
			'player-combinator',
			'research-combinator',
			'crafting_combinator:crafting-combinator',
			'crafting_combinator:recipe-combinator',
			'item-sensor',
		},
		['circuit-misc'] = {
			'improved-combinator',
			'improved-combinator-input',
			'improved-combinator-output',
			'compact-combinator',
			'compact-combinator-io',
			'compact-combinator-port',
			'compaktcircuit-processor',
			'compaktcircuit-processor_1x1',
			'compaktcircuit-iopoint',
			'compaktcircuit-internal_iopoint',
			'compaktcircuit-internal_connector',
			'compaktcircuit-display',
			'compaktcircuit-input',
			'hps:fo-optical-connector',
			'hps:fo-oc-power-pole',
			'hps:fo-oc-io_pin',
			'hps:fo-oc-io_pin_one',
		},
		['circuit-signs'] = {
			'pda-road-sign-speed-limit',
			'pda-road-sign-speed-unlimit',
			'pda-road-sign-stop',
			'pda-road-sensor',
		},
	}
	
	for subgroup, list in pairs(regroup) do
		for _, key in pairs(list) do
			if data.raw["item"][key] and data.raw["item"][key].subgroup == 'circuit-network' then
				data.raw["item"][key].subgroup = subgroup
			end
		end
	end
end

if mods["SwapableCombinators"] then
	if not ( mods["crafting_combinator"] or mods["stack-combinator"] )then
		local pro = {
			name = "production-control-circuitry",
			type = "technology",
			order = "lum-sc-pro",
		
			icon = "__SwapableCombinators__/graphics/technology/production-control-circuitry.png",
			icon_size = 256,
			
			unit = {
				count = 80,
				time = 15,
				ingredients = {
					{"automation-science-pack", 1},
					{"logistic-science-pack", 1}
				}
			},
			prerequisites = {
				"circuit-network",
				"automation-2"
			},
			effects = {
				-- Filled below
			}
		}
		
		log("Adding technology " .. pro.name)
		data:extend({pro})
	end
	
	local pro = data.raw["technology"]["production-control-circuitry"]
	
	if mods["crafting_combinator_xeraph"] then
		table.insert(pro.effects, {type  = "unlock-recipe", recipe = "crafting_combinator:crafting-combinator"})
		table.insert(pro.effects, {type  = "unlock-recipe", recipe = "crafting_combinator:recipe-combinator"})
	end
end
