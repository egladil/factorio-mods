
function make_cavern_autoplace_setting(name, sort, hide)
	return 
	{
		{
			type = "double-setting",
			name = "egladil-supermodded-cavern-" .. name .. "-frequency",
			setting_type = "runtime-global",
			minimum_value = 0,
			maximum_value = 10,
			default_value = 1,
			order = sort .. "-a",
			hidden = hide
		},
		{
			type = "double-setting",
			name = "egladil-supermodded-cavern-" .. name .. "-size",
			setting_type = "runtime-global",
			minimum_value = 0,
			maximum_value = 10,
			default_value = 1,
			order = sort .. "-b",
			hidden = hide
		},
		{
			type = "double-setting",
			name = "egladil-supermodded-cavern-" .. name .. "-richness",
			setting_type = "runtime-global",
			minimum_value = 0,
			maximum_value = 10,
			default_value = 1,
			order = sort .. "-c",
			hidden = hide
		},
	}
end


local no_surfaces = not mods["Surfaces_Reloaded"]
local no_angelsrefining = not mods["angelsrefining"]
local no_angelspetrochem = not mods["angelspetrochem"]

data:extend(make_cavern_autoplace_setting("coal", "a", no_surfaces))
	
for i=1,6 do
	data:extend(make_cavern_autoplace_setting("angels-ore" .. i, "b-" .. i, no_surfaces or no_angelsrefining))
end

data:extend(make_cavern_autoplace_setting("copper", "c-1", no_surfaces or not no_angelsrefining))
data:extend(make_cavern_autoplace_setting("iron", "c-2", no_surfaces or not no_angelsrefining))
data:extend(make_cavern_autoplace_setting("stone", "c-3", no_surfaces or not no_angelsrefining))
data:extend(make_cavern_autoplace_setting("uranium", "c-4", no_surfaces or not no_angelsrefining))

data:extend(make_cavern_autoplace_setting("angels-fissure", "d-1", no_surfaces or no_angelspetrochem))
data:extend(make_cavern_autoplace_setting("angels-natural-gas", "d-2", no_surfaces or no_angelspetrochem))

data:extend(make_cavern_autoplace_setting("crude-oil", "d-3", no_surfaces))

data:extend(make_cavern_autoplace_setting("cold", "e-1", no_surfaces))
data:extend(make_cavern_autoplace_setting("hot", "e-2", no_surfaces))

data:extend(make_cavern_autoplace_setting("enemy-base", "z", no_surfaces))
