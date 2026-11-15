
if mods["angelsindustries"] or mods["bobwarfare"] then
	data.raw["recipe"]["atomic-bomb"].ingredients =
      {
        {"rocket-control-unit", 10},
        {"explosives", 5},
        {"egladil-atomic-warhead", 1},
      }
	table.insert(data.raw["technology"]["atomic-bomb"].effects, {type = "unlock-recipe", recipe = "egladil-atomic-warhead"})
end

if mods["angelsindustries"] then
	data.raw["recipe"]["angels-atomic-bomb"] = data.raw["recipe"]["egladil-atomic-warhead-angel"]
	data.raw["recipe"]["angels-atomic-bomb"].name = "angels-atomic-bomb"
	data.raw["recipe"]["egladil-atomic-warhead-angel"] = nil
	data.raw["recipe"]["angels-atomic-bomb-2"] = data.raw["recipe"]["egladil-atomic-warhead-angel-2"]
	data.raw["recipe"]["angels-atomic-bomb-2"].name = "angels-atomic-bomb-2"
	data.raw["recipe"]["egladil-atomic-warhead-angel-2"] = nil
end

if mods["bobwarfare"] then
	data.raw["recipe"]["atomic-artillery-shell"].normal.ingredients =
      {
        {"steel-plate", 6},
        {"plastic-bar", 6},
        {"explosives", 10},
        {"egladil-atomic-warhead", 1},
      }
	data.raw["recipe"]["atomic-artillery-shell"].expensive.ingredients =
      {
        {"steel-plate", 12},
        {"plastic-bar", 12},
        {"explosives", 10},
        {"egladil-atomic-warhead", 1},
      }
	table.insert(data.raw["technology"]["bob-atomic-artillery-shell"].effects, {type = "unlock-recipe", recipe = "egladil-atomic-warhead"})
	if mods["angelsindustries"] then
		table.insert(data.raw["technology"]["bob-atomic-artillery-shell"].effects, {type = "unlock-recipe", recipe = "angels-atomic-bomb"})
		table.insert(data.raw["technology"]["bob-atomic-artillery-shell"].effects, {type = "unlock-recipe", recipe = "angels-atomic-bomb-2"})
	end
end
