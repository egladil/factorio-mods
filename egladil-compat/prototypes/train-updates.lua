
if mods["Realistic_Electric_Trains"] and mods["bobvehicleequipment"] then
	data.raw["locomotive"]["ret-electric-locomotive"].equipment_grid = "bob-locomotive"
	data.raw["locomotive"]["ret-electric-locomotive-mk2"].equipment_grid = "bob-locomotive-2"
	data.raw["locomotive"]["ret-modular-locomotive"].equipment_grid = "egladil-bob-modular-locomotive"
end

local function set_type(name)
  local train_type
  if string.find(name,"crawler") then
    train_type="crawlertrain" --angelsmods.addons.mobility.crawlertrain
  elseif string.find(name,"petro") then
    train_type="petrotrain" --angelsmods.addons.mobility.petrotrain
  elseif string.find(name,"smelting") then
    train_type="smeltingtrain" --angelsmods.addons.mobility.smeltingtrain
  else
    log("wrong train finding string for: "..name)
  end
  return train_type
end

if mods["angelsaddons-mobility"] then
	if mods["Krastorio2"] then
		for _, entity_type_name in pairs {
		  "angels-crawler-locomotive",
		  "angels-crawler-locomotive-tender",
		  "angels-petro-locomotive",
		  "angels-smelting-locomotive",
		  "angels-smelting-locomotive-tender"
		} do
			local entity_type_tiers = angelsmods.addons.mobility[set_type(entity_type_name)].tier_amount
			if entity_type_tiers > 1 then
			  for entity_tier = 1, entity_type_tiers, 1 do
				local entity_name = entity_type_name
				if entity_tier > 1 then
				  entity_name = entity_name .. "-" .. entity_tier
				end
				
				log("Updating fuel for: " .. entity_name)
				
				local source = data.raw["locomotive"][entity_name].energy_source
				if source and source.type == "burner" then
					source.fuel_categories = { "chemical", "kr-vehicle-fuel" }
				end
			  end
			end		
		end
	end
	
	if mods["SchallCircuitGroup"] then
		data.raw["item-subgroup"]["angels-vehicle-train-crawler"].group = 'transport'
		data.raw["item-subgroup"]["angels-petrotrain"].group = 'transport'
		data.raw["item-subgroup"]["angels-smeltingtrain"].group = 'transport'
	end
end
