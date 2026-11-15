
local tech = data.raw.technology['circuit-network']
local recipes = {
    'egladil-asteroid-combinator',
    'egladil-electric-network-sensor',
    'egladil-ghost-combinator',
    'egladil-inventory-sensor',
    'egladil-location-combinator',
    'egladil-platform-combinator',
    'egladil-property-combinator',
    'egladil-stack-combinator',
    'egladil-status-panel',
}

for _, name in pairs(recipes) do
    if data.raw.recipe[name] then
        meld.meld(tech, {effects = meld.append({{type = 'unlock-recipe', recipe = name}})})
    end
end
