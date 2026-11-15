
local function find_ingredient(recipe, name)
	if recipe.ingredients == nil then
		return nil
	end

	for _, ingredient in pairs(recipe.ingredients) do
		if ingredient.name == name then
			return ingredient
		end
	end

	return nil
end

local function find_product(recipe, name)
	if recipe.results == nil then
		return nil
	end

	for _, result in pairs(recipe.results) do
		if result.name == name then
			return result
		end
	end

	return nil
end

local function find_main_product(recipe)
	if recipe.results == nil then
		return nil
	end

	local main_product = recipe.main_product or recipe.name

	local first = nil

	for _, result in pairs(recipe.results) do
		if result.name == main_product then
			return result
		end

		if first == nil then
			first = result
		end
	end
	
	return first
end

local function rescale_result_helper(result, multiplier)
	if result.amount ~= nil then
		result.amount = result.amount * multiplier
	end
	
	if result.amount_min ~= nil then
		result.amount_min = result.amount_min * multiplier
	end
	
	if result.amount_max ~= nil then
		result.amount_max = result.amount_max * multiplier
	end

	if result.ignored_by_stats ~= nil then
		result.ignored_by_stats = result.ignored_by_stats * multiplier
	end

	if result.ignored_by_productivity ~= nil then
		result.ignored_by_productivity = result.ignored_by_productivity * multiplier
	end
end

local function rescale_cost(recipe, multiplier)
	log(('Scaling cost of %s by %d'):format(recipe.name,  multiplier))

	if recipe.ingredients ~= nil then
		for _, ingredient in pairs(recipe.ingredients) do
			ingredient.amount = ingredient.amount * multiplier

			if ingredient.ignored_by_stats ~= nil then
				ingredient.ignored_by_stats = ingredient.ignored_by_stats * multiplier
			end
		end
	end

	if recipe.energy_required ~= nil then
		recipe.energy_required = recipe.energy_required * multiplier
	end
	
	local main_product = recipe.main_product or recipe.name

	if recipe.results ~= nil then
		for _, result in pairs(recipe.results) do
			if result.name == main_product then
				goto continue
			end

			rescale_result_helper(result, multiplier)

			::continue::
		end
	end
end

local function rescale_main_product(recipe, multiplier)
	local main_product = find_main_product(recipe)

	if main_product ~= nil then
		rescale_result_helper(main_product, multiplier)
	end
end

local function replace_ingredient(recipe, from_ingredient, to_ingredient)
	log(('Replacing ingredient in %s from %s to %s'):format(recipe.name,  from_ingredient, to_ingredient))

	if recipe.ingredients ~= nil then
		for _, ingredient in pairs(recipe.ingredients) do
			if ingredient.name == from_ingredient then
				ingredient.name = to_ingredient
			end
		end
	end
end


local multiplier = settings.startup['egladil-balance-science-cost'].value

-- 
rescale_cost(data.raw['recipe']['metallurgic-science-pack'], multiplier)
rescale_cost(data.raw['recipe']['agricultural-science-pack'], multiplier)
rescale_cost(data.raw['recipe']['electromagnetic-science-pack'], multiplier)
rescale_cost(data.raw['recipe']['cryogenic-science-pack'], multiplier)
rescale_cost(data.raw['recipe']['promethium-science-pack'], multiplier)


local space_science = data.raw['recipe']['space-science-pack']
local space_science_iron = find_ingredient(space_science, 'iron-plate')
local space_science_iron_amount = space_science_iron and space_science_iron.amount

rescale_cost(space_science, multiplier)

if space_science_iron then
	space_science_iron.name = 'steel-plate'
	if space_science_iron_amount then
		space_science_iron.amount = space_science_iron_amount
	end
end

table.insert(space_science.ingredients, {type = 'item', name = 'uranium-fuel-cell', amount = 1})
rescale_main_product(space_science, 2)
