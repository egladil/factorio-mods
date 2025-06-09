
local event_manager = {}

local callbacks = {}

function event_manager.register(evt, id, callback)
    if type(evt) == 'table' then
        for _,v in ipairs(evt) do
            event_manager.register(v, id, callback)
        end
        return
    end

    local list = callbacks[evt]
    if not list then
        list = {}
        callbacks[evt] = list

        script.on_event(evt, function(...)
            for _,f in pairs(list) do
                f(...)
            end
        end)
    end

    list[id] = callback
end

function event_manager.unregister(evt, id)
    if type(evt) == 'table' then
        for _,v in ipairs(evt) do
            event_manager.unregister(v, id)
        end
        return
    end

    local list = callbacks[evt]
    if not list then
        return
    end

    list[id] = nil
end

return event_manager
