
local enable_update_cavern_surface = false

function update_cavern_autoplace(autoplace_controls, type_name)
	if not settings.global["egladil-supermodded-cavern-" .. type_name .. "-frequency"] then
		return
	end
	
	local info = {
		frequency = settings.global["egladil-supermodded-cavern-" .. type_name .. "-frequency"].value,
		size = settings.global["egladil-supermodded-cavern-" .. type_name .. "-size"].value,
		richness = settings.global["egladil-supermodded-cavern-" .. type_name .. "-richness"].value
	}
		
--	if info.frequency > 0 and info.size > 0 and info.richness > 0 then
		autoplace_controls[type_name] = info
--	end
end

function update_cavern_surface(surface)
	local map_gen_settings = surface.map_gen_settings
	
	if not map_gen_settings.autoplace_controls then
		map_gen_settings.autoplace_controls = {}
	end
	
	for name, proto in pairs(game.autoplace_control_prototypes) do
		update_cavern_autoplace(map_gen_settings.autoplace_controls, name)
	end

--	for i=1,6 do
--		update_cavern_autoplace(map_gen_settings.autoplace_controls, "angels-ore" .. i)
--	end
	
--	update_cavern_autoplace(map_gen_settings.autoplace_controls, "coal")

	map_gen_settings.seed = map_gen_settings.seed + surface.index

	surface.map_gen_settings = map_gen_settings
	log(serpent.block(surface.map_gen_settings))
end


script.on_event({defines.events.on_surface_created},
	function (e)
		if not enable_update_cavern_surface then
			return
		end

		local surface = game.get_surface(e.surface_index)
		if surface then
			if string.find(surface.name, "surfacesmod-cavern-", 0, true) then
				log("nauvis => " .. surface.name .. ': ' .. serpent.block(game.get_surface("nauvis").map_gen_settings))
				update_cavern_surface(surface)
			elseif string.find(surface.name, "nauvis-caves:") then
				remote.call('RSO', 'ignoreSurface', surface.name)
			end
		end
	end
)

-- script.on_event(defines.events.on_chart_tag_added, function(event)
-- 	if event.tag.text ~= 'tag' then
-- 		return
-- 	end

-- 	local surface = game.surfaces['nauvis-caves:-1']
-- 	if not surface then
-- 		return
-- 	end

-- 	game.print('Ignoring caves')

-- 	remote.call('RSO', 'ignoreSurface', surface.name)

-- 	game.print('Deleting resources')

-- 	local resources = surface.find_entities_filtered{type = "resource"}
-- 	for _, resource in ipairs(resources) do
-- 		resource.destroy()
-- 	end
-- end)

