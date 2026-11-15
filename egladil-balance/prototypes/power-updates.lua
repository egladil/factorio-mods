
local heating_tower = data.raw['reactor']['heating-tower']

if heating_tower then
	local energy_source = heating_tower.energy_source
	if energy_source then
		energy_source.effectivity = 1
	end
end
