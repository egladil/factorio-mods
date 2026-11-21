-- Phase 5: latency balancing. Every operand of every combinator must come from the same input tick.
--
-- External reads (and constants) have depth 0, an op has depth 1 + max(operand depth). An operand that
-- arrives k ticks early is delayed through a chain of k delay ops. There is one chain per source value,
-- so consumers that need different delays tap the same chain at different levels.
-- An external read that has to be delayed starts its chain with a delay op that doubles as the load onto
-- the bus.

local ir = require('lib.compiler.codegen.blueprint.ir')
local signals = require('lib.compiler.codegen.blueprint.signals')
local op_kinds = require('lib.compiler.codegen.blueprint.op-kinds')

local latency = {}

--- @param ctx table
--- @param chain table
--- @param j integer
local function make_level(ctx, chain, j)
    local op = ctx.new_op('delay', chain.pos)
    op.depth = chain.base_depth + j
    op.chain = chain
    op.chain_level = j
    op.tapped = false

    local source = chain.source
    if j > 1 then
        source = {source = 'op', op = chain.levels[j - 1]}
    end

    local cb = {operation = '+', second_constant = 0, output_signal = ir.zero}
    op.cb = cb
    cb.first_signal = source.signal or ir.zero
    cb.first_signal_networks = source.networks
    ir.add_read(op, source, {tbl = cb, sig = 'first_signal', net = 'first_signal_networks'})
    if ir.is_vector(source) then
        op.shape = 'vector'
    end

    chain.levels[j] = op
end

--- @param ctx table
--- @param operand table
--- @param k integer how many ticks to delay
--- @param private boolean? the consumer needs a dedicated net, never the bus
--- @param pos CompilerSimplePosition|integer
--- @return table operand
local function tap(ctx, operand, k, private, pos)
    local key = ir.read_key(operand) .. (private and ':p' or '')
    local chain = ctx.chains[key]
    if not chain then
        chain = {source = operand, levels = {}, base_depth = ir.operand_depth(operand), private = private, pos = pos}
        ctx.chains[key] = chain
    end

    for j = #chain.levels + 1, k do
        make_level(ctx, chain, j)
    end

    local level = chain.levels[k]
    if not private then
        level.tapped = true -- something other than the next delay step reads it: it goes on the bus
    end
    return {source = 'op', op = level}
end

--- @param ctx table
function latency.run(ctx)
    ctx.chains = {}

    local count = #ctx.ops -- delay ops appended below already have their depth
    for i = 1, count do
        local op = ctx.ops[i]
        local kind = op_kinds.get(op.kind)

        if kind.input_model == 'none' then
            op.depth = 0
        elseif not op.depth then
            -- the members of a group share one depth: balance them together
            local members = op.group and op.group.members or {op}
            local depth = 0
            for _, member in ipairs(members) do
                for _, read in ipairs(member.reads) do
                    read.depth = ir.operand_depth(read.operand)
                    depth = math.max(depth, read.depth)
                end
            end

            for _, member in ipairs(members) do
                local member_kind = op_kinds.get(member.kind)
                local extra = 0
                for _, read in ipairs(member.reads) do
                    local shift = depth - read.depth
                    local private = false
                    if member_kind.input_model == 'whole_input' then
                        -- a whole-input combinator reads red + green: only a direct external read with
                        -- both networks is already alone on its inputs
                        local operand = read.operand
                        local direct = operand.source == 'external' and operand.networks.red and operand.networks.green
                        if not direct then
                            shift = shift + 1
                            private = true
                            extra = 1
                        end
                    end
                    if shift > 0 then
                        local operand = read.operand
                        if operand.source == 'external' and signals.is_wildcard(operand.signal) and operand.signal.name ~= 'signal-each' then
                            -- anything/everything cannot be delayed themselves: delay `each` and let the
                            -- consumer read the wildcard from the delayed net
                            read.signal_override = operand.signal
                            operand = {source = 'external', signal = ir.each, networks = operand.networks}
                        end
                        read.operand = tap(ctx, operand, shift, private, member.pos)
                    end
                end
                member.depth = depth + extra + 1
            end
        end
    end
end

--- @param ctx table
--- @param operand_op table
--- @return SignalID
local function signal_of(operand_op)
    if operand_op.shape == 'vector' then
        return ir.each
    end
    return operand_op.out_signal
end
latency.signal_of = signal_of

--- Decides where each op's output goes and allocates the temporary signals.
--- @param ctx table
function latency.place(ctx)
    for _, op in ipairs(ctx.ops) do
        local fixed_output = op_kinds.get(op.kind).fixed_output
        if op == ctx.root or (ctx.root.group and op.group == ctx.root.group) then
            op.placement = 'port'
        elseif fixed_output and op.shape == 'scalar' then
            op.placement = 'private'
            op.out_signal = fixed_output
        elseif op.shape == 'vector' or (op.kind == 'delay' and not op.tapped) then
            op.placement = 'private'
        else
            op.placement = 'bus'
        end
    end

    for _, op in ipairs(ctx.ops) do
        if op.placement == 'bus' then
            op.out_signal = ctx.new_temp(op)
        elseif op.placement == 'private' and op.shape == 'scalar' and op.chain then
            -- an untapped delay step keeps the name of its source: `t + 0 -> t`
            local base = op.chain.source
            if op.chain.private and base.source == 'op' then
                -- a whole-input combinator reads a real signal, not a temporary
                op.out_signal = ir.zero
            else
                op.out_signal = base.source == 'op' and signal_of(base.op) or base.signal
            end
        end
    end
end

return latency
