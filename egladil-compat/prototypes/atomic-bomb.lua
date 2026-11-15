
if mods["angelsindustries"] or mods["bobwarfare"] then
	data:extend({
	  {
		type = "item",
		name = "egladil-atomic-warhead",
		icon = "__egladil-compat__/graphics/icons/atomic-warhead.png",
		icon_size = 64, icon_mipmaps = 4,
		subgroup = "ammo",
		order = "e[artillery-shell]-a[atomic-warhead]",
		stack_size = 20
	  },
	  {
		type = "recipe",
		name = "egladil-atomic-warhead",
		enabled = false,
		energy_required = 50,
		icons={
		  {icon = "__egladil-compat__/graphics/icons/atomic-warhead.png", icon_size = 64, icon_mipmaps = 4},
		  {icon = "__angelsrefining__/graphics/icons/num_1.png", icon_size=32, scale = 0.32, shift = {-12, -12}}
		},
		ingredients =
		{
		  {"steel-plate", 3},
		  {"advanced-circuit", 1},
		  {"explosives", 5},
		  {"uranium-235", 30}
		},
		result = "egladil-atomic-warhead"
	  },
	})
end

if mods["angelsindustries"] then
	data:extend({
	  {
		type = "recipe",
		name = "egladil-atomic-warhead-angel",
		enabled = false,
		energy_required = 50,
		icons={
		  {icon = "__egladil-compat__/graphics/icons/atomic-warhead.png", icon_size = 64, icon_mipmaps = 4},
		  {icon = "__angelsrefining__/graphics/icons/num_2.png", icon_size=32, scale = 0.32, shift = {-12, -12}}
		},
		ingredients =
		{
		  {"steel-plate", 3},
		  {"advanced-circuit", 1},
		  {"explosives", 5},
		  {"plutonium-240", 30}
		},
		result = "egladil-atomic-warhead"
	  },
	  {
		type = "recipe",
		name = "egladil-atomic-warhead-angel-2",
        category = "advanced-chemistry",
		enabled = false,
		energy_required = 50,
		icons={
		  {icon = "__egladil-compat__/graphics/icons/atomic-warhead.png", icon_size = 64, icon_mipmaps = 4},
		  {icon = "__angelsrefining__/graphics/icons/num_3.png", icon_size=32, scale = 0.32, shift = {-12, -12}}
		},
		ingredients =
		{
		  {type = "item", name = "steel-plate", amount = 6},
		  {type = "item", name = "advanced-circuit", amount = 2},
		  {type = "item", name = "explosives", amount = 10},
		  {type = "fluid", name = "gas-deuterium", amount = 3600},
		  {type = "item", name = "angels-muon-fusion-catalyst", amount = 1}
		},
		results =
		{
		  {type = "item", name = "egladil-atomic-warhead", amount = 2}
		},
	  },
	})
end
