
if mods["cargo-ships"] and mods["bobvehicleequipment"] then
	data:extend({
		{
			type = "equipment-category",
			name = "ship"
		},
		{
			type = "equipment-grid",
			name = "egladil-bob-boat",
			width = 8,
			height = 4,
			equipment_categories = {"ship", "vehicle", "car"}
		},
		{
			type = "equipment-grid",
			name = "egladil-bob-cargo_ship",
			width = 16,
			height = 12,
			equipment_categories = {"ship", "vehicle", "train", "locomotive", "cargo-wagon"}
		},
		{
			type = "equipment-grid",
			name = "egladil-bob-oil_tanker",
			width = 16,
			height = 12,
			equipment_categories = {"ship", "vehicle", "train", "locomotive"}
		}
	})
end

if mods["Realistic_Electric_Trains"] and mods["bobvehicleequipment"] then
	data:extend({
		{
			type = "equipment-grid",
			name = "egladil-bob-modular-locomotive",
			width = 8,
			height = 4,
			equipment_categories = { "train", "vehicle", "locomotive", "electric-loco-modules" }
		},
	})
end
