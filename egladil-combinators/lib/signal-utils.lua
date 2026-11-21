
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

signal_utils.connector_names = table.inverted(defines.wire_connector_id)

signal_utils.wire_types = {
    [defines.wire_connector_id.circuit_red] = defines.wire_type.red,
    [defines.wire_connector_id.combinator_input_red] = defines.wire_type.red,
    [defines.wire_connector_id.combinator_output_red] = defines.wire_type.red,
    [defines.wire_connector_id.circuit_green] = defines.wire_type.green,
    [defines.wire_connector_id.combinator_input_green] = defines.wire_type.green,
    [defines.wire_connector_id.combinator_output_green] = defines.wire_type.green,
    [defines.wire_connector_id.pole_copper] = defines.wire_type.copper,
    [defines.wire_connector_id.power_switch_left_copper] = defines.wire_type.copper,
    [defines.wire_connector_id.power_switch_right_copper] = defines.wire_type.copper,
}

signal_utils.input_wires = {
    defines.wire_connector_id.combinator_input_green,
    defines.wire_connector_id.combinator_input_red,
}

signal_utils.output_wires = {
    defines.wire_connector_id.combinator_output_red,
    defines.wire_connector_id.combinator_output_green,
}

signal_utils.io_wires = {
    defines.wire_connector_id.combinator_input_red,
    defines.wire_connector_id.combinator_output_red,
    defines.wire_connector_id.combinator_input_green,
    defines.wire_connector_id.combinator_output_green,
}

signal_utils.aux_wires = {
    defines.wire_connector_id.circuit_red,
    defines.wire_connector_id.circuit_green,
}

--- @param entity LuaEntity
--- @param direction ('input'|'output'|'io')?
--- @return defines.wire_connector_id[]
function signal_utils.get_wires(entity, direction)
    local type = entity.type
    if type == 'arithmetic-combinator' or type == 'decider-combinator' or type == 'selector-combinator' then
        if direction == 'input' then
            return signal_utils.input_wires
        elseif direction == 'output' then
            return signal_utils.output_wires
        else
            return signal_utils.io_wires
        end
    end

    return signal_utils.aux_wires
end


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

--- @param signal LogisticFilter
local function fix_signal_quality(signal)
    if type(signal.value) == 'table' and not signal.value.quality then
        signal.value.quality='normal'
    end
end

--- @param section LuaLogisticSection
--- @param signals LogisticFilter[]
function signal_utils.update_signals(section, signals)
    --- @type LogisticFilter[]
    local filters = {}

    for _, signal in pairs(signals) do
        if signal.min ~= 0 then
            fix_signal_quality(signal)
            table.insert(filters, signal)
            if #filters >= 1000 then
                log('Too many signals')
                break
            end
        end
    end

    section.filters = filters
end

--- @param entity LuaEntity
--- @param signals LogisticFilter[]
function signal_utils.set_signals(entity, signals)
    local control = entity.get_or_create_control_behavior() --[[@as LuaConstantCombinatorControlBehavior?]]--
    if not control then
        return nil
    end

    for _, section in pairs(control.sections) do
        control.remove_section(section.index)
    end

    --- @type LogisticFilter[]
    local filters = {}

    for _, signal in pairs(signals) do
        if signal.min ~= 0 then
            fix_signal_quality(signal)
            table.insert(filters, signal)
            if #filters >= 1000 then
                local section = control.add_section()
                section.filters = filters
                filters = {}
            end
        end
    end

    if #filters > 0 then
        local section = control.add_section()
        section.filters = filters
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
    if type(lhs) ~= 'string' then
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

--- @param a boolean?
--- @param b boolean?
--- @return boolean
local function override_bool(a, b)
    if a ~= nil then
        return a
    end

    return b
end

--- @param protos table<string, data.Prototype>
--- @param overrides data.VirtualSignalPrototype?
--- @param icon_function (fun(prototype: data.Prototype): flib.Array<IconData>)?
--- @param name_function (fun(prototype: data.Prototype): LocalisedString)?
--- @param subgroup_function (fun(prototype: data.Prototype): string)?
function signal_utils.add_signal_prototypes(protos, overrides, icon_function, name_function, subgroup_function)
    for _, prototype in pairs(protos) do
        local old_signal = data.raw['virtual-signal'][prototype.name]
        if old_signal and not old_signal.added_by_egladil_combinators then
            goto continue
        end

        local signal = {
            type = 'virtual-signal',
            name = prototype.name,
            order = overrides.order or prototype.order,
            localised_name = (name_function and name_function(prototype)) or
                                overrides.localised_name or
                                prototype.localised_name or
                                {('%s-name.%s'):format(prototype.type, prototype.name)},
            localised_description = overrides.localised_description or prototype.localised_description,
            factoriopedia_description = overrides.factoriopedia_description or prototype.factoriopedia_description,
            subgroup = (subgroup_function and subgroup_function(prototype)) or
                            overrides.subgroup or
                            prototype.subgroup,
            hidden = override_bool(overrides.hidden, prototype.hidden),
            hidden_in_factoriopedia = override_bool(overrides.hidden_in_factoriopedia, prototype.hidden_in_factoriopedia),
            parameter = override_bool(overrides.parameter, prototype.parameter),
            factoriopedia_simulation = overrides.factoriopedia_simulation or prototype.factoriopedia_simulation,

            factoriopedia_alternative = overrides.factoriopedia_alternative or prototype.factoriopedia_alternative,
            custom_tooltip_fields = overrides.custom_tooltip_fields or prototype.custom_tooltip_fields,

            icons = (icon_function and icon_function(prototype)) or overrides.icons or prototype.icons,

            added_by_egladil_combinators = true,
        }

        if not signal.icons then
            signal.icon = overrides.icon or prototype.icon or '__core__/graphics/icons/unknown.png'
            signal.icon_size = overrides.icon_size or prototype.icon_size
        end

        signal = table.deep_copy(signal)

        if data.raw['virtual-signal'][prototype.name] then
            data.raw['virtual-signal'][prototype.name] = signal
        else
            data:extend({signal})
        end

        ::continue::
    end
end

return signal_utils
