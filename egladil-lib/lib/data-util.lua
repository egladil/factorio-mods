
local math = require('__egladil-lib__.lib.math')
local table = require('__egladil-lib__.lib.table')

local data_util = {}

for name, func in pairs(require('__flib__.data-util')) do
    data_util[name] = func
end

--- @param v data.IngredientPrototype|data.ProductPrototype 
--- @param replace string?
--- @param scaling number?
local function update_ingredient_or_result(v, replace, scaling)
    if replace then
        v.name = replace
    end

    if scaling == nil or scaling == 1 then
        return
    end

    if v.amount then
        v.amount = v.amount * scaling
    end
    if v.amount_min then
        v.amount_min = v.amount_min * scaling
    end
    if v.amount_max then
        v.amount_max = v.amount_max * scaling
    end
    if v.ignored_by_productivity then
        v.ignored_by_productivity = v.ignored_by_productivity * scaling
    end
    if v.ignored_by_stats then
        v.ignored_by_stats = v.ignored_by_stats * scaling
    end
end

--- @param recipe data.RecipePrototype
--- @param resource string
--- @param replace string?
--- @param scaling number?
function data_util.update_ingredient(recipe, resource, replace, scaling)
    for _,ingredient in pairs(recipe.ingredients) do
        if ingredient.name == resource then
            update_ingredient_or_result(ingredient, replace, scaling)
        end
    end
end

--- @param recipe data.RecipePrototype
--- @param resource string
--- @param replace string?
--- @param scaling number?
function data_util.update_result(recipe, resource, replace, scaling)
    for _,result in pairs(recipe.results) do
        if result.name == resource then
            update_ingredient_or_result(result, replace, scaling)
        end
    end
end

---@param recipe data.RecipePrototype
---@param ratio Ratio?
---@param ignored flib.Array<string>?
function data_util.rescale_recipe_yield(recipe, ratio, ignored)
    local ignored_keys = {}
    if ignored then
        for _,key in pairs(ignored) do
            ignored_keys[key] = true
        end
    end

    local multiplier = ratio and (ratio.multiplier or ratio[1]) or 1
    local divisor = ratio and (ratio.divisor or ratio[2]) or 1

    local gcd_scale = math.gcd({multiplier, divisor})
    multiplier = multiplier / gcd_scale
    divisor = divisor / gcd_scale

    local numbers = {}

    ---@param v data.IngredientPrototype|data.ProductPrototype
    ---@param key string
    ---@param x integer
    local function multiply_and_add_to_numbers(v, key, x)
        if ignored_keys[v.name] or not v[key] then
            return
        end

        local ignored = v.ignored_by_stats or 0
        local value = (v[key] - ignored) * x
        v[key] = ignored + value
        if value > 0 then
            table.insert(numbers, value)
        end
    end

    for _,v in pairs(recipe.ingredients) do
        multiply_and_add_to_numbers(v, 'amount', divisor)
    end

    for _,v in pairs(recipe.results) do
        multiply_and_add_to_numbers(v, 'amount', multiplier)
        multiply_and_add_to_numbers(v, 'amount_min', multiplier)
        multiply_and_add_to_numbers(v, 'amount_max', multiplier)
    end

    local gcd = math.gcd(numbers)

    local energy = recipe.energy_required or 0.5
    recipe.energy_required = energy * multiplier / gcd

    if gcd == 1 then
        return
    end
    
    ---@param v data.IngredientPrototype|data.ProductPrototype
    ---@param key string
    ---@param x integer
    local function do_divide(v, key, x)
        if ignored_keys[v.name] or not v[key] then
            return
        end
        
        local ignored = v.ignored_by_stats or 0
        v[key] = (v[key] - ignored) / x + ignored
    end

    for _,v in pairs(recipe.ingredients) do
        do_divide(v, 'amount', gcd)
    end
    
    for _,v in pairs(recipe.results) do
        do_divide(v, 'amount', gcd)
        do_divide(v, 'amount_min', gcd)
        do_divide(v, 'amount_max', gcd)
    end
end

return data_util
