
local schedule_ = {}

--- @param condition CircuitCondition)?
--- @return BlueprintItemIDAndQualityIDPair?
local function get_item(condition)
    local signal = condition.first_signal
    if not signal then
        return nil
    end

    local quality = signal.quality
    if type(quality) == 'table' then
        quality = quality.name
    end

    return {name=signal.name, quality=quality}
end

--- @param hub LuaEntity
--- @param condition CircuitCondition
local function platform_item_count_condition(hub, condition)
    local inventory = hub.get_inventory(defines.inventory.hub_main)
    if not inventory then
        return false
    end

    local item = get_item(condition)
    if not item then
        return false
    end

    local count = inventory.get_item_count(item --[[@as ItemIDAndQualityIDPair]])
    return signal_utils.compare_values(condition.comparator, count, condition.constant or 0)
end

--- @param train LuaTrain
--- @param condition CircuitCondition
local function train_item_count_condition(train, condition)
    local item = get_item(condition)
    if not item then
        return false
    end

    local count = train.get_item_count(item --[[@as ItemFilter.struct]])
    return signal_utils.compare_values(condition.comparator, count, condition.constant or 0)
end

--- @param train LuaTrain
--- @param condition CircuitCondition
local function train_fluid_count_condition(train, condition)
    local item = get_item(condition)
    if not item then
        return false
    end

    local count = train.get_fluid_count(item.name)
    return signal_utils.compare_values(condition.comparator, count, condition.constant or 0)
end

--- @param train LuaTrain
--- @param condition CircuitCondition
local function train_fuel_count_condition_all(train, condition)
    local item = get_item(condition)
    if not item then
        return false
    end

    local count = 0

    for _,locomotive in pairs(train.locomotives.front_movers) do
        local inventory = locomotive.get_fuel_inventory()
        local value = inventory and inventory.get_item_count(item --[[@as ItemIDAndQualityIDPair]]) or 0
        count = count + value
    end
    for _,locomotive in pairs(train.locomotives.back_movers) do
        local inventory = locomotive.get_fuel_inventory()
        local value = inventory and inventory.get_item_count(item --[[@as ItemIDAndQualityIDPair]]) or 0
        count = count + value
    end

    return signal_utils.compare_values(condition.comparator, count, condition.constant or 0)
end

--- @param train LuaTrain
--- @param condition CircuitCondition
local function train_fuel_count_condition_any(train, condition)
    local item = get_item(condition)
    if not item then
        return false
    end

    local constant = condition.constant or 0

    for _,locomotive in pairs(train.locomotives.front_movers) do
        local inventory = locomotive.get_fuel_inventory()
        local count = inventory and inventory.get_item_count(item --[[@as ItemIDAndQualityIDPair]]) or 0
        if signal_utils.compare_values(condition.comparator, count, constant) then
            return true
        end
    end
    for _,locomotive in pairs(train.locomotives.back_movers) do
        local inventory = locomotive.get_fuel_inventory()
        local count = inventory and inventory.get_item_count(item --[[@as ItemIDAndQualityIDPair]]) or 0
        if signal_utils.compare_values(condition.comparator, count, constant) then
            return true
        end
    end

    return false
end

--- @param filter CompiledLogisticFilter
local function get_filter_key(filter)
    return ('%s:%s'):format(filter.name or '', filter.quality or '')
end

--- @param filters flib.Array<CompiledLogisticFilter>
--- @return table<string, table>
local function get_filter_counts(filters)
    local counts = {}
    for _,filter in pairs(filters) do
        local key = get_filter_key(filter)
        
        local entry = counts[key]
        if not entry then
            entry = {item = {name=filter.name, quality=filter.quality}, count=0}
            counts[key] = entry
        end

        entry.count = entry.count + filter.count
    end

    return counts
end

--- @param hub LuaEntity
--- @param item BlueprintItemIDAndQualityIDPair|'any'|'all'
local function is_request_satisfied(hub, item)
    local inventory = hub.get_inventory(defines.inventory.hub_main)
    if not inventory then
        return false
    end

    local logistic_point = hub.get_logistic_point(defines.logistic_member_index.space_platform_hub_requester)
    if not logistic_point then
        return false
    end

    local filters = logistic_point.filters
    if not filters or #filters == 0 then
        return true
    end

    if item == 'any' then
        local counts = get_filter_counts(filters)
        for _,filter in pairs(counts) do
            local count = inventory.get_item_count(filter.item)
            if count >= filter.count then
                return true
            end
        end
        return false
    elseif item == 'all' then
        local counts = get_filter_counts(filters)
        for _,filter in pairs(counts) do
            local count = inventory.get_item_count(filter.item)
            if count < filter.count then
                return false
            end
        end
        return true
    else
        local count = inventory.get_item_count(item --[[@as ItemIDAndQualityIDPair]])
        for _,filter in pairs(filters) do
            if filter.name == item.name and filter.quality == item.quality then
                count = count - filter.count
                if count < 0 then
                    return false
                end
            end
        end
    end

    return true
end

--- @param platform LuaSpacePlatform
--- @param planet string?
local function is_import_zero(platform, planet)
    local location = platform.space_location
    if not location then
        return false
    end

    if planet and location.name ~= planet then
        return false
    end

    local hub = platform.hub
    if not hub then
        return false
    end
    
    local hub_inventory = hub.get_inventory(defines.inventory.hub_main)
    if not hub_inventory then
        return false
    end

    local logistic_point = hub.get_logistic_point(defines.logistic_member_index.space_platform_hub_provider)
    if not logistic_point then
        return false
    end

    for _,requester in pairs(logistic_point.logistic_network.requester_points) do
        local inventory = requester.owner.get_inventory(defines.inventory.cargo_landing_pad_main)
        if not inventory then
            goto continue
        end

        local filters = requester.filters
        if not filters or #filters == 0 then
            goto continue
        end

        for _,filter in pairs(filters) do
            --- @type ItemIDAndQualityIDPair
            local item = {name=filter.name, quality=filter.quality}
            local count = inventory.get_item_count(item)
            if count < filter.count and hub_inventory.get_item_count(item) <= 0 then
                return true
            end
        end

        ::continue::
    end

    return false
end

--- @param train LuaTrain
local function is_train_full(train)
    for _,wagon in pairs(train.cargo_wagons) do
            local inventory = wagon.get_inventory(defines.inventory.cargo_wagon)
            if inventory and not inventory.is_full() then
                return false
            end
        end
        for _,wagon in pairs(train.fluid_wagons) do
            local count = wagon.get_fluid_count()
            local capacity = wagon.prototype.get_fluid_capacity(wagon.quality)
            if count < capacity then
                return false
            end
        end
        return true
end

--- @param train LuaTrain
local function is_train_empty(train)
    for _,wagon in pairs(train.cargo_wagons) do
        local inventory = wagon.get_inventory(defines.inventory.cargo_wagon)
        if inventory and not inventory.is_empty() then
            return false
        end
    end
    for _,wagon in pairs(train.fluid_wagons) do
        local count = wagon.get_fluid_count()
        if count > 0 then
            return false
        end
    end
    return true
end

--- @param train LuaTrain
local function is_train_fuel_full(train)
    for _,locomotive in pairs(train.locomotives.front_movers) do
        local inventory = locomotive.get_fuel_inventory()
        if inventory and not inventory.is_full() then
            return false
        end
    end
    for _,locomotive in pairs(train.locomotives.back_movers) do
        local inventory = locomotive.get_fuel_inventory()
        if inventory and not inventory.is_full() then
            return false
        end
    end
    return true
end

--- @param train LuaTrain
--- @param name string
--- @param mode 'full'|'not-full'
local function check_destination(train, name, mode)
    local entity = train.front_stock or train.back_stock
    if not entity then
        return false
    end

    local stations = game.train_manager.get_train_stops{
        surface = entity.surface,
        force = entity.force,
        station_name = name,
        is_full = (mode == 'full'),
        is_disabled = false,
        is_connected_to_rail = true,
    }

    if #stations == 0 then
        return false
    end

    local path = game.train_manager.request_train_path{
        type = 'any-goal-accessible',
        train = train,
        goals = stations,
    }
    
    return path.found_path
end

--- @param platform LuaSpacePlatform
--- @param condition WaitCondition
function schedule_.evaluate_platform_wait_condition(platform, condition)
    local hub = platform.hub

    if condition.type == 'time' then
        local ticks = platform.get_schedule().ticks_in_station
        return ticks >= condition.ticks
    elseif condition.type == 'full' then
        local inventory = hub and hub.get_inventory(defines.inventory.hub_main)
        return inventory and inventory.is_full()
    elseif condition.type == 'empty' then
        local inventory = hub and hub.get_inventory(defines.inventory.hub_main)
        return inventory and inventory.is_empty()
    elseif condition.type == 'not_empty' then
        local inventory = hub and hub.get_inventory(defines.inventory.hub_main)
        return inventory and not inventory.is_empty()
    elseif condition.type == 'item_count' then
        local circuit_condition = condition.condition --[[@as CircuitCondition?]]
        return (hub and circuit_condition) and platform_item_count_condition(hub, circuit_condition) or false
    elseif condition.type == 'circuit' then
        local circuit_condition = condition.condition --[[@as CircuitCondition?]]
        return (hub and circuit_condition) and signal_utils.evaluate_condition(hub, circuit_condition) or false
    elseif condition.type == 'inactivity' then
        local activity_tick = platform.get_schedule().tick_of_last_activity
        local ticks = game.tick - activity_tick
        return ticks >= condition.ticks
    elseif condition.type == 'robots_inactive' then
        return true
    elseif condition.type == 'fluid_count' then
        return false
    elseif condition.type == 'passenger_present' then
        return hub and hub.player and true or false
    elseif condition.type == 'passenger_not_present' then
        return hub and not hub.player and true or false
    elseif condition.type == 'fuel_item_count_all' then
        return false
    elseif condition.type == 'fuel_item_count_any' then
        return false
    elseif condition.type == 'fuel_full' then
        return false
    elseif condition.type == 'destination_full_or_no_path' then
        return platform.state == defines.space_platform_state.no_path
    elseif condition.type == 'request_satisfied' then
        local item = condition.condition --[[@as BlueprintItemIDAndQualityIDPair?]]
        return hub and item and is_request_satisfied(hub, item)
    elseif condition.type == 'request_not_satisfied' then
        local item = condition.condition --[[@as BlueprintItemIDAndQualityIDPair?]]
        return hub and item and not is_request_satisfied(hub, item)
    elseif condition.type == 'all_requests_satisfied' then
        return hub and is_request_satisfied(hub, 'all')
    elseif condition.type == 'any_request_not_satisfied' then
        return hub and not is_request_satisfied(hub, 'all')
    elseif condition.type == 'any_request_zero' then
        return is_import_zero(platform)
    elseif condition.type == 'any_planet_import_zero' then
        return is_import_zero(platform, condition.planet)
    elseif condition.type == 'specific_destination_full' then
        return false
    elseif condition.type == 'specific_destination_not_full' then
        return true
    elseif condition.type == 'at_station' then
        return platform.state == defines.space_platform_state.waiting_at_station and platform.space_location.name == condition.station
    elseif condition.type == 'not_at_station' then
        return platform.state ~= defines.space_platform_state.waiting_at_station or platform.space_location.name ~= condition.station
    elseif condition.type == 'damage_taken' then
        local damage = condition.damage
        if not damage then
            return false
        end

        local sum = 0
        for _,tile in pairs(platform.damaged_tiles) do
            sum = sum + tile.damage
            if sum >= damage then
                return true
            end
        end

        return false
    end

    return false
end

--- @param train LuaTrain
--- @param condition WaitCondition
function schedule_.evaluate_train_wait_condition(train, condition)
    if condition.type == 'time' then
        local ticks = train.get_schedule().ticks_in_station
        return ticks >= condition.ticks
    elseif condition.type == 'full' then
        return is_train_full(train)
    elseif condition.type == 'empty' then
        return is_train_empty(train)
    elseif condition.type == 'not_empty' then
        return not is_train_empty(train)
    elseif condition.type == 'item_count' then
        local circuit_condition = condition.condition --[[@as CircuitCondition?]]
        return circuit_condition and train_item_count_condition(train, circuit_condition) or false
    elseif condition.type == 'circuit' then
        local circuit_condition = condition.condition --[[@as CircuitCondition?]]
        local station = train.station
        return (circuit_condition and station) and signal_utils.evaluate_condition(station, circuit_condition) or false
    elseif condition.type == 'inactivity' then
        local activity_tick = train.get_schedule().tick_of_last_activity
        local ticks = game.tick - activity_tick
        return ticks >= condition.ticks
    elseif condition.type == 'robots_inactive' then
        -- TODO
    elseif condition.type == 'fluid_count' then
        local circuit_condition = condition.condition --[[@as CircuitCondition?]]
        return circuit_condition and train_fluid_count_condition(train, circuit_condition) or false
    elseif condition.type == 'passenger_present' then
        return #train.passengers > 0
    elseif condition.type == 'passenger_not_present' then
        return #train.passengers == 0
    elseif condition.type == 'fuel_item_count_all' then
        local circuit_condition = condition.condition --[[@as CircuitCondition?]]
        return circuit_condition and train_fuel_count_condition_all(train, circuit_condition) or false
    elseif condition.type == 'fuel_item_count_any' then
        local circuit_condition = condition.condition --[[@as CircuitCondition?]]
        return circuit_condition and train_fuel_count_condition_any(train, circuit_condition) or false
    elseif condition.type == 'fuel_full' then
        return is_train_fuel_full(train)
    elseif condition.type == 'destination_full_or_no_path' then
        return train.state == defines.train_state.destination_full or train.state == defines.train_state.no_path
    elseif condition.type == 'request_satisfied' then
        return false
    elseif condition.type == 'request_not_satisfied' then
        return false
    elseif condition.type == 'all_requests_satisfied' then
        return false
    elseif condition.type == 'any_request_not_satisfied' then
        return false
    elseif condition.type == 'any_request_zero' then
        return false
    elseif condition.type == 'any_planet_import_zero' then
        return false
    elseif condition.type == 'specific_destination_full' then
        local station = condition.station
        return station and check_destination(train, station, 'full')
    elseif condition.type == 'specific_destination_not_full' then
        local station = condition.station
        return station and check_destination(train, station, 'not-full')
    elseif condition.type == 'at_station' then
        local train_station = train.station and train.station.backer_name
        local condition_station = condition.station
        return train.state == defines.train_state.wait_station and (not condition_station or condition_station == train_station)
    elseif condition.type == 'not_at_station' then
        local train_station = train.station and train.station.backer_name
        local condition_station = condition.station
        return train.state ~= defines.train_state.wait_station or (condition_station and condition_station ~= train_station)
    elseif condition.type == 'damage_taken' then
        return false
    end

    return false
end

--- @param owner LuaTrain|LuaSpacePlatform
--- @param conditions flib.Array<WaitCondition>
--- @param evaluate_condition (fun(train: LuaTrain, condition: WaitCondition):boolean)|(fun(platform: LuaSpacePlatform, condition: WaitCondition):boolean)
local function evaluate_wait_conditions(owner, conditions, evaluate_condition)
    local result = true

    for i,condition in ipairs(conditions) do
        if i > 1 and condition.compare_type == 'or' then
            if result then
                return true
            end
            result = true
        end

        result = result and evaluate_condition(owner, condition)
    end

    return result
end

--- @param platform LuaSpacePlatform
--- @param conditions flib.Array<WaitCondition>
function schedule_.evaluate_platform_wait_conditions(platform, conditions)
    return evaluate_wait_conditions(platform, conditions, schedule_.evaluate_platform_wait_condition)
end

--- @param train LuaTrain
--- @param conditions flib.Array<WaitCondition>
function schedule_.evaluate_train_wait_conditions(train, conditions)
    return evaluate_wait_conditions(train, conditions, schedule_.evaluate_train_wait_condition)
end

--- @param schedule LuaSchedule
--- @param conditions flib.Array<WaitCondition>
function schedule_.evaluate_wait_conditions(schedule, conditions)
    local owner = schedule.owner
    if not owner or not owner.valid then
        return false
    elseif owner.object_name == 'LuaTrain' then
        return schedule_.evaluate_train_wait_conditions(owner, conditions)
    elseif owner.object_name == 'LuaSpacePlatform' then
        return schedule_.evaluate_platform_wait_conditions(owner, conditions)
    end

    return false
end

return schedule_
