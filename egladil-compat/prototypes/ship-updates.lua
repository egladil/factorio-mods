
if mods["cargo-ships"] and mods["bobvehicleequipment"] then
	data.raw["car"]["indep-boat"].equipment_grid = "egladil-bob-boat"
	data.raw["cargo-wagon"]["boat"].equipment_grid = "egladil-bob-boat"
	data.raw["cargo-wagon"]["cargo_ship"].equipment_grid = "egladil-bob-cargo_ship"
	data.raw["fluid-wagon"]["oil_tanker"].equipment_grid = "egladil-bob-oil_tanker"
end
