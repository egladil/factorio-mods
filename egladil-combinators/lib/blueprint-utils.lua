
local blueprint_utils = {}

--- @param type string
local function is_combinator(type)
    return type == 'arithmetic-combinator' or
           type == 'decider-combinator' or
           type == 'selector-combinator' or
           type == 'constant-combinator'
end

--- @param s string
--- @return string
local function trim(s)
    return s:match("^%s*(.-)%s*$")
end

--- @param s string
--- @return flib.Array<string>
local function split_and_trim(s)
    local result = {}

    for item in (s .. ","):gmatch("(.-),") do
        table.insert(result, trim(item))
    end

    return result
end

--- @param hidden HiddenCompositeFunctions
--- @param hidden_id uint32
--- @param composite CompositeEntity
--- @param blueprint_data table
--- @return table<string, flib.Array<LuaEntity>>?
function blueprint_utils.create_logic(hidden, hidden_id, composite, blueprint_data)
    local entities = hidden.create_entities(composite, hidden_id, blueprint_data)

    if not entities then
        return nil
    end

    log('Created: ' .. #entities)

    local result = {}

    for _, entity in pairs(entities) do
        if not is_combinator(entity.type) then
            goto continue
        end

        local tags = split_and_trim(entity.combinator_description)
        if #tags == 0 then
            goto continue
        end

        for _,tag in pairs(tags) do
            local array = result[tag]
            if not array then
                array = {}
                result[tag] = array
            end

            table.insert(array, entity)
        end

        ::continue::
    end

    result.all = entities

    return result
end

return blueprint_utils
