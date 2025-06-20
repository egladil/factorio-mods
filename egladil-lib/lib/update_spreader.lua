
local update_spreader = {}

--- @class UpdateSpreaderEntry
--- @field id integer
--- @field handler function

--- @type {[integer]: {[integer]: flib.Array<UpdateSpreaderEntry>}}
local spread_updates = {}

function update_spreader.get_next_id()
    storage.update_spreader_id = storage.update_spreader_id or 0
    storage.update_spreader_id = storage.update_spreader_id + 1
    return storage.update_spreader_id
end

--- @param rate integer
--- @param id integer
--- @param handler function
function update_spreader.register(rate, id, handler)
    spread_updates[rate] = spread_updates[rate] or {}
    local by_rate = spread_updates[rate]

    local when = 1 + (id % rate)
    local updates = by_rate[when] or {}
    by_rate[when] = updates

    table.insert(updates, {id = id, handler = handler})
end

--- @param id integer
function update_spreader.unregister(rate, id)
    local by_rate = spread_updates[rate]
    if not by_rate then
        return
    end

    local when = 1 + (game.tick % rate)
    local updates = by_rate[when]
    if not updates then
        return
    end

    for i=#updates,1,-1 do
        if updates[i].id == id then
            table.remove(updates, i)
        end
    end
end

function update_spreader.on_tick()
    for rate, by_rate in pairs(spread_updates) do
        local when = 1 + (game.tick % rate)
        local updates = by_rate[when]

        if updates then
            for _, entry in ipairs(updates) do
                entry.handler()
            end
        end
    end
end

return update_spreader
