-- Combinator IR shared by all blueprint codegen phases.
--
-- op: {id, kind, shape = 'scalar'|'vector', cb, reads, read_by_key, pos, depth, out_signal, placement}
--   cb         control behavior payload, patched at emission (see reads)
--   reads      list of read: {key, operand, patches = {{tbl, sig, net}}}
--   placement  'port' (root), 'bus' (scalar on the shared bus) or 'private' (dedicated nets)
-- operand: {source='constant', value} | {source='external', signal, networks} | {source='op', op}

local signals = require('lib.compiler.codegen.blueprint.signals')

local ir = {}

--- @type SignalID
ir.each = {type = 'virtual', name = 'signal-each'}
--- @type SignalID
ir.zero = {type = 'virtual', name = 'signal-0'}

--- @param node CompilerAstNode?
--- @return CompilerSimplePosition|integer
function ir.pos(node)
    if node and node.pos then
        return node.pos.extended
    end
    return 0
end

--- @param ast CompilerAstNode
--- @param options CompilerBlueprintCodegenOptions?
function ir.new_ctx(ast, options)
    local ctx = {
        ast = ast,
        options = options or {},
        ops = {},
        memo = {},
        in_progress = {},
    }

    --- @param kind string
    --- @param pos CompilerSimplePosition|integer?
    function ctx.new_op(kind, pos)
        local op = {
            id = #ctx.ops + 1,
            kind = kind,
            shape = 'scalar',
            reads = {},
            read_by_key = {},
            pos = pos or 0,
        }
        ctx.ops[#ctx.ops + 1] = op
        return op
    end

    return ctx
end

--- Orders ops so that every op comes after the ops it reads, and renumbers them. Lowering creates a
--- decider before the ops its operands lower to.
--- @param ctx table
function ir.sort_topologically(ctx)
    local sorted, visited = {}, {}
    local function visit(op)
        if visited[op] then
            return
        end
        visited[op] = true
        -- the members of a group sit together: they must be balanced to one depth
        local members = op.group and op.group.members or {op}
        for _, member in ipairs(members) do
            visited[member] = true
            for _, read in ipairs(member.reads) do
                if read.operand.source == 'op' then
                    visit(read.operand.op)
                end
            end
        end
        for _, member in ipairs(members) do
            sorted[#sorted + 1] = member
        end
    end
    for _, op in ipairs(ctx.ops) do
        visit(op)
    end
    for index, op in ipairs(sorted) do
        op.id = index
    end
    ctx.ops = sorted
end

--- @param operand table
--- @return string
function ir.read_key(operand)
    if operand.source == 'op' then
        return 'o' .. operand.op.id
    end
    local s = operand.signal
    return table.concat({
        'e', s.type or 'item', s.name, s.quality or '',
        operand.networks.red and 'r' or '-',
        operand.networks.green and 'g' or '-',
    }, ':')
end

--- @param op table
--- @param operand table
--- @param patch {tbl: table, sig: string, net: string}
function ir.add_read(op, operand, patch)
    local key = ir.read_key(operand)
    local read = op.read_by_key[key]
    if not read then
        read = {key = key, operand = operand, patches = {}}
        op.read_by_key[key] = read
        op.reads[#op.reads + 1] = read
    end
    read.patches[#read.patches + 1] = patch
    return read
end

--- Vector operands carry a set of signals: `each` externally, or the output of a vector op.
--- @param operand table
function ir.is_vector(operand)
    if operand.source == 'op' then
        return operand.op.shape == 'vector'
    elseif operand.source == 'external' then
        return operand.signal.name == 'signal-each' and (operand.signal.type == nil or operand.signal.type == 'virtual')
    end
    return false
end

--- @param operand table
--- @return integer
function ir.operand_depth(operand)
    if operand.source == 'op' then
        return operand.op.depth
    end
    return 0
end

--- @param networks CircuitNetworkSelection?
--- @return CircuitNetworkSelection
function ir.networks(networks)
    if not networks then
        return {red = true, green = true}
    end
    return {red = networks.red ~= false, green = networks.green ~= false}
end

--- @param operand table
--- @param msg string
function ir.check_not_wildcard(operand, node)
    if operand.source == 'external' and signals.is_wildcard(operand.signal) and operand.signal.name ~= 'signal-each' then
        error({
            message = ('%s can only be used in decider combinator conditions and outputs'):format(operand.signal.name:gsub('^signal%-', '')),
            pos = ir.pos(node),
        })
    end
end

return ir
