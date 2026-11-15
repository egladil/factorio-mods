
meld.meld(data.raw.technology['rocket-silo'], {
    effects = meld.append({
        { type = 'unlock-recipe', recipe = 'egladil-robo-hub-starter-pack' },
    }),
})


local chest_base_name = 'egladil-space-'
local chest_variants = {
    'passive-provider-chest',
    'active-provider-chest',
    'storage-chest',
    'buffer-chest',
    'requester-chest',
}

local chest_unlocks = {}
for _,variant in pairs(chest_variants) do
    table.insert(chest_unlocks, { type = 'unlock-recipe', recipe = chest_base_name .. variant })
end

meld.meld(data.raw.technology['rocket-silo'], {
    effects = meld.append(chest_unlocks),
})
