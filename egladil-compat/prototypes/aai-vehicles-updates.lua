
if mods["bobvehicleequipment"] then
	if mods["aai-vehicles-chaingunner"] then
		data.raw["car"]["vehicle-chaingunner"].equipment_grid = "bob-car"
	end
	
	if mods["aai-vehicles-flame-tank"] then
		data.raw["car"]["vehicle-flame-tank"].equipment_grid = "bob-tank"
	end

	if mods["aai-vehicles-flame-tumbler"] then
		data.raw["car"]["vehicle-flame-tumbler"].equipment_grid = "bob-car"
	end
	
	if mods["aai-vehicles-hauler"] then
		data.raw["car"]["vehicle-hauler"].equipment_grid = "bob-car"
	end
	
	if mods["aai-vehicles-laser-tank"] then
		data.raw["car"]["vehicle-laser-tank"].equipment_grid = "bob-tank"
	end
	
	if mods["aai-vehicles-miner"] then
		data.raw["car"]["vehicle-miner"].equipment_grid = "bob-car"
		data.raw["car"]["vehicle-miner-mk2"].equipment_grid = "bob-car"
		data.raw["car"]["vehicle-miner-mk3"].equipment_grid = "bob-car"
		data.raw["car"]["vehicle-miner-mk4"].equipment_grid = "bob-car"
		data.raw["car"]["vehicle-miner-mk5"].equipment_grid = "bob-car"
	end
	
	if mods["aai-vehicles-warden"] then
		data.raw["car"]["vehicle-warden"].equipment_grid = "bob-tank"
	end
end
