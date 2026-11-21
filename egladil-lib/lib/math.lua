local math = {}

for name, func in pairs(_G.math) do
    math[name] = func
end

for name, func in pairs(require('__flib__.math')) do
    math[name] = func
end


--- @class (exact) Ratio.struct
--- @field multiplier integer
--- @field divisor integer
--- @alias Ratio (Ratio.struct)|({[1]:double, [2]:double})


--- @param current_average number
--- @param new_sample number
--- @param sampling_time number
--- @param averaging_time number
--- @return number
function math.running_average(current_average, new_sample, sampling_time, averaging_time)
    local old_weight = math.max(averaging_time - sampling_time, 0)
    local total_weight = old_weight + sampling_time
    if total_weight <= 0 then
        return current_average
    end

    return (current_average * old_weight + new_sample * sampling_time) / total_weight
end

---@param a integer
---@param b integer
---@return integer
local function gcd_ab(a, b)
    if b == 0 then
        return a
    else
        return gcd_ab(b, a % b)
    end
end

--- @param numbers flib.Array<integer>
--- @return integer
function math.gcd(numbers)
    if #numbers == 0 then
        return 1
    end

    local result = numbers[1]
    for index=2,#numbers do
        result = gcd_ab(result, numbers[index])
    end

    return result
end

return math
