
local signal_utils = {}

signal_utils.comparators = {
    ['='] = function(a, b) return a == b end,
    ['>'] = function(a, b) return a > b end,
    ['<'] = function(a, b) return a < b end,
    ['≥'] = function(a, b) return a >= b end,
    ['>='] = function(a, b) return a >= b end,
    ['≤'] = function(a, b) return a <= b end,
    ['<='] = function(a, b) return a <= b end,
    ['≠'] = function(a, b) return a ~= b end,
    ['!='] = function(a, b) return a ~= b end,
}

--- @param comparator ComparatorString?
function signal_utils.compare_values(comparator, a, b)
    if not comparator then
        return a < b
    end

    local comp = signal_utils.comparators[comparator]
    if not comp then
        return a < b
    end

    return comp(a, b)
end

--- @param entity LuaEntity
--- @param condition CircuitCondition
--- @param wire_connector_id defines.wire_connector_id?
--- @param extra_wire_connector_id defines.wire_connector_id?
function signal_utils.evaluate_condition(entity, condition, wire_connector_id, extra_wire_connector_id)
    local first_signal = condition.first_signal
    if not first_signal then
        return false
    end

    if not wire_connector_id then
        if extra_wire_connector_id then
            wire_connector_id = extra_wire_connector_id
            extra_wire_connector_id = nil
        elseif entity.type == 'arithmetic-combinator' or entity.type == 'decider-combinator' or entity.type == 'selector-combinator'  then
            wire_connector_id = defines.wire_connector_id.combinator_input_red
            extra_wire_connector_id = defines.wire_connector_id.combinator_input_green
        else
            wire_connector_id = defines.wire_connector_id.circuit_red
            extra_wire_connector_id = defines.wire_connector_id.circuit_green
        end
    end

    local a = entity.get_signal(first_signal, wire_connector_id, extra_wire_connector_id)

    local second_signal = condition.second_signal
    local b = second_signal and entity.get_signal(second_signal, wire_connector_id, extra_wire_connector_id) or condition.constant or 0

    return signal_utils.compare_values(condition.comparator, a, b)
end

--- @param entity LuaEntity
function signal_utils.clear_control_section(entity)
    local control = entity.get_or_create_control_behavior() --[[@as LuaConstantCombinatorControlBehavior?]]--
    if not control then
        return
    end

    for _, section in pairs(control.sections) do
        control.remove_section(section.index)
    end
end

--- @param entity LuaEntity
--- @return LuaLogisticSection?
function signal_utils.recreate_control_section(entity)
    local control = entity.get_or_create_control_behavior() --[[@as LuaConstantCombinatorControlBehavior?]]--
    if not control then
        return nil
    end

    for _, section in pairs(control.sections) do
        control.remove_section(section.index)
    end

    return control.add_section()
end

--- @enum FlowStatisticsMode
signal_utils.FlowStatisticsMode = {
    Input = 0,
    Output = 1,
    Storage = 2,
}

--- @param section LuaLogisticSection
--- @param signals LogisticFilter[]
function signal_utils.update_signals(section, signals)
    local slot = 1
    for _, signal in pairs(signals) do
        if signal.value ~= 0 then
            if type(signal.value) == 'table' and not signal.value.quality then
                signal.value.quality='normal'
            end

            section.set_slot(slot, signal)
            slot = slot + 1
        end
    end
end

--- @param signals LogisticFilter[]
--- @param flow_statistics LuaFlowStatistics
--- @param count boolean?
--- @param mode FlowStatisticsMode
--- @param converter (fun(name: string, quality: LuaQualityPrototype, value: double): double)?
function signal_utils.flow_to_signals(signals, flow_statistics, count, mode, converter)
    local counts
    local category
    if mode == signal_utils.FlowStatisticsMode.Storage then
        counts = flow_statistics.storage_counts
        category = 'storage'
    elseif mode == signal_utils.FlowStatisticsMode.Input then
        counts = flow_statistics.input_counts
        category = 'input'
    else
        counts = flow_statistics.output_counts
        category = 'output'
    end

    local sum = 0
    if converter then
        if count then
            for name,_ in pairs(counts) do
                for _,quality in pairs(prototypes.quality) do
                    local value = flow_statistics.get_flow_count{
                        name = {name=name, quality=quality},
                        category = category,
                        precision_index = defines.flow_precision_index.five_seconds,
                        count = true,
                    }
                    value = converter(name, quality, value)
                    if value > 0 then
                        sum = sum + value
                        table.insert(signals, {
                            value = {type = 'entity', name = name, quality=quality},
                            min = value,
                        })
                    end
                end
            end
        else
            for name,_ in pairs(counts) do
                for _,quality in pairs(prototypes.quality) do
                    local value = 60 * flow_statistics.get_flow_count{
                        name = {name=name, quality=quality},
                        category = category,
                        precision_index = defines.flow_precision_index.five_seconds,
                    }
                    value = converter(name, quality, value)
                    if value > 0 then
                        sum = sum + value
                        table.insert(signals, {
                            value = {type = 'entity', name = name, quality=quality},
                            min = value,
                        })
                    end
                end
            end
        end
    else
        if count then
            for name,_ in pairs(counts) do
                for _,quality in pairs(prototypes.quality) do
                    local value = flow_statistics.get_flow_count{
                        name = {name=name, quality=quality},
                        category = category,
                        precision_index = defines.flow_precision_index.five_seconds,
                        count = true,
                    }
                    if value > 0 then
                        sum = sum + value
                        table.insert(signals, {
                            value = {type = 'entity', name = name, quality=quality},
                            min = value,
                        })
                    end
                end
            end
        else
            for name,_ in pairs(counts) do
                for _,quality in pairs(prototypes.quality) do
                    local value = 60 * flow_statistics.get_flow_count{
                        name = {name=name, quality=quality},
                        category = category,
                        precision_index = defines.flow_precision_index.five_seconds,
                    }
                    if value > 0 then
                        sum = sum + value
                        table.insert(signals, {
                            value = {type = 'entity', name = name, quality=quality},
                            min = value,
                        })
                    end
                end
            end
        end
    end

    return sum
end

--- @param signals LogisticFilter[]
--- @param divisor? number
function signal_utils.round(signals, divisor)
    if divisor then
        for _, signal in pairs(signals) do
            signal.min = math.round(signal.min / divisor)
        end
    else
        for _, signal in pairs(signals) do
            signal.min = math.round(signal.min)
        end
    end
end

--- @param signals LogisticFilter[]
--- @param reference number
--- @param log_signal (SignalFilter|SignalID)?
function signal_utils.log_scale_if_needed(signals, reference, log_signal)
    local divisor = 1
    local lg = 0
    if reference >= 2147483647 then
        lg = math.floored(math.log(reference, 10), 3) - 6
        divisor = math.pow(10, lg)
    end

    signal_utils.round(signals, divisor)
    
    if log_signal then
        table.insert(signals, {
            value = log_signal,
            min = lg,
        })
    end
    
    return lg
end

--- @param signal SignalID|string
--- @return SignalID
function signal_utils.as_signal(signal)
    if type(signal) ~= 'string' then
        return signal
    end

    if prototypes.item[signal] then
        return {type='item', name=signal}
    elseif prototypes.fluid[signal] then
        return {type='fluid', name=signal}
    elseif prototypes.virtual_signal[signal] then
        return {type='virtual', name=signal}
    elseif prototypes.entity[signal] then
        return {type='entity', name=signal}
    elseif prototypes.recipe[signal] then
        return {type='recipe', name=signal}
    elseif prototypes.space_location[signal] then
        return {type='space-location', name=signal}
    elseif prototypes.asteroid_chunk[signal] then
        return {type='asteroid-chunk', name=signal}
    elseif prototypes.quality[signal] then
        return {type='quality', name=signal}
    else
        return {name=signal}
    end
end

--- @param lhs SignalID|string
--- @param comparator ComparatorString
--- @param rhs SignalID|string|int32
--- @return DeciderCombinatorCondition
function signal_utils.condition(lhs, comparator, rhs)
    lhs = signal_utils.as_signal(lhs)

    if type(rhs) == 'number' then
        return {first_signal = lhs, comparator = comparator, constant = rhs}
    end
        
    rhs = signal_utils.as_signal(rhs)
    return {first_signal = lhs, comparator = comparator, second_signal = rhs}
end

return signal_utils
