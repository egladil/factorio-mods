
if mods["cargo-ships"] and mods["bobvehicleequipment"] then
	data.raw["car"]["indep-boat"].equipment_grid = "pdx-bob-boat"
	data.raw["cargo-wagon"]["boat"].equipment_grid = "pdx-bob-boat"
	data.raw["cargo-wagon"]["cargo_ship"].equipment_grid = "pdx-bob-cargo_ship"
	data.raw["fluid-wagon"]["oil_tanker"].equipment_grid = "pdx-bob-oil_tanker"
end
