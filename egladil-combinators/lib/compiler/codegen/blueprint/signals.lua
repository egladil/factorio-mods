-- Pool of temporary signals for values that live on the internal bus.

local signals = {}

local wildcard = {
    ['signal-each'] = true,
    ['signal-anything'] = true,
    ['signal-everything'] = true,
    ['signal-unknown'] = true,
}

--- @param signal SignalID
--- @return boolean
function signals.is_wildcard(signal)
    return (signal.type == nil or signal.type == 'virtual') and wildcard[signal.name] == true
end

--- @param signal SignalID
--- @return string
function signals.key(signal)
    return (signal.type or 'item') .. '/' .. signal.name
end

--- Every signal that appears anywhere in the AST.
--- @param ast CompilerAstNode
--- @return table<string, true>
function signals.collect_used(ast)
    local used = {}
    local seen = {}
    local function walk(node)
        if type(node) ~= 'table' or seen[node] then
            return
        end
        seen[node] = true
        if node.kind == 'signal' then
            used[signals.key(node.signal)] = true
        end
        walk(node.operand)
        walk(node.left)
        walk(node.right)
        walk(node.condition)
        walk(node.then_branch)
        walk(node.else_branch)
        for _, arg in pairs(node.arguments or {}) do
            walk(arg)
        end
    end
    walk(ast)
    return used
end

--- Installs ctx.new_temp.
--- @param ctx table
--- @param excluded SignalID[] signals that must not be used (root output)
function signals.new_pool(ctx, excluded)
    local used = signals.collect_used(ctx.ast)
    for _, s in pairs(excluded) do
        used[signals.key(s)] = true
    end

    --- @type SignalID[]
    local pool = {}
    local options = ctx.options
    if options and options.temporary_signals then
        for _, s in ipairs(options.temporary_signals) do
            local signal = {type = s.type or 'virtual', name = s.name}
            if not used[signals.key(signal)] then
                pool[#pool + 1] = signal
            end
        end
    else
        local names = {}
        for name in pairs(prototypes.virtual_signal) do
            if not wildcard[name] and not name:find('^parameter%-') and not used['virtual/' .. name] then
                names[#names + 1] = name
            end
        end
        table.sort(names)
        for _, name in ipairs(names) do
            pool[#pool + 1] = {type = 'virtual', name = name}
        end
    end

    local next_index = 1
    ctx.temp_count = 0
    --- @param op table the op that needs the temporary (error position)
    ctx.new_temp = function(op)
        local s = pool[next_index]
        if not s then
            error({message = 'Out of temporary signals', pos = op and op.pos or 0})
        end
        next_index = next_index + 1
        ctx.temp_count = ctx.temp_count + 1
        return {type = s.type, name = s.name}
    end
end

return signals
