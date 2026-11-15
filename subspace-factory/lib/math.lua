local math = {}

for name, func in pairs(require('__flib__/math')) do
    math[name] = func
end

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

return math
