
local heating_tower = data.raw['reactor']['heating-tower']
if heating_tower then
    heating_tower.consumption = '12MW'
    heating_tower.energy_source.effectivity = 1
    heating_tower.neighbour_bonus = 0.1
end

heating_tower = data.raw['heat-assembling-machine'] and data.raw['heat-assembling-machine']['muluna-vacuum-heating-tower']
if heating_tower then
    heating_tower.consumption = '12MW'
    heating_tower.effectivity = 1.1
    heating_tower.crafting_speed = 12 * 1.1
    for _,v in pairs(heating_tower.custom_tooltip_fields) do
        if v.name == 'description.effectivity' then
            v.value = '110%'
        end
    end
end

heating_tower = data.raw['reactor']['electric-heating-tower']
if heating_tower then
    heating_tower.neighbour_bonus = 0.1
end
