
local random = {}

--- @param seed integer
function random.seeded_generator(seed)
    local generator = game.create_random_generator()
    generator.re_seed(seed)
    return generator
end

--- @class WeightAndValue
--- @field weight number
--- @field value any

--- @param data flib.Array<WeightAndValue>
--- @param generator LuaRandomGenerator
function random.weighted_in_list(data, generator)
    local total_weight = 0
    for _, entry in ipairs(data) do
        total_weight = total_weight + entry.weight
    end

    local rand
    if generator then
        rand = generator()
    else
        rand = math.random()
    end
    rand = rand * total_weight

    local sum = 0
    local last = nil
    for _, entry in ipairs(data) do
        sum = sum + entry.weight
        if rand < sum then
            return entry.value
        end

        last = entry.value
    end

    return last
end

return random
