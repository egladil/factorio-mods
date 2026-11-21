-- Phase 1: lower the resolved + optimized AST to a combinator IR (see ir.lua).

local utils = require('lib.compiler.utils')
local decider_codegen = require('lib.compiler.codegen.decider-combinator')
local ir = require('lib.compiler.codegen.blueprint.ir')
local signals = require('lib.compiler.codegen.blueprint.signals')
local op_kinds = require('lib.compiler.codegen.blueprint.op-kinds')

local lowering = {}

--- @type table<string, fun(ctx: table, node: CompilerAstNode): table>
local intrinsic_lowerers = {}

--- Registers the lowering of an intrinsic. A new intrinsic needs a resolver entry, a lowering function
--- registered here and an op kind in op-kinds.lua.
--- @param name string
--- @param fn fun(ctx: table, node: CompilerAstNode): table
function lowering.register_intrinsic(name, fn)
    intrinsic_lowerers[name] = fn
end

--- @param message string
--- @param node CompilerAstNode?
local function fail(message, node)
    error({message = message, pos = ir.pos(node)})
end

local lower

-- The optimizer flattens chains of an operator into variadic intrinsics and leaves them in the AST.
--- @type table<string, {operation: ArithmeticCombinatorParameterOperation, identity: integer}>
local variadic_arithmetic = {
    sum = {operation = '+', identity = 0},
    prod = {operation = '*', identity = 1},
    ['and'] = {operation = 'AND', identity = -1},
    ['or'] = {operation = 'OR', identity = 0},
    xor = {operation = 'XOR', identity = 0},
}
--- @type table<string, {op: CompilerBinaryOperator, identity: boolean}>
local variadic_boolean = {
    ['and'] = {op = '&&', identity = true},
    ['or'] = {op = '||', identity = false},
    xor = {op = '!=', identity = false},
}

--- Boolean variadic intrinsics become a chain of binary nodes, which the decider tiling understands.
--- @param node CompilerAstNode
--- @return CompilerAstNode
local function expand_boolean_intrinsic(node)
    if node.kind == 'intrinsic' and node.type == 'boolean' and variadic_boolean[node.name] then
        return utils.expand_general_intrinsic(node --[[@as CompilerAstNodeIntrinsic]], variadic_boolean[node.name])
    end
    return node
end

--- @param operand table
--- @param prefix 'first'|'second'
local function set_operand(op, cb, prefix, operand, node)
    if operand.source == 'constant' then
        cb[prefix .. '_constant'] = operand.value
        return
    end
    ir.check_not_wildcard(operand, node)
    local signal = operand.signal or ir.zero
    cb[prefix .. '_signal'] = signal
    cb[prefix .. '_signal_networks'] = operand.networks
    ir.add_read(op, operand, {tbl = cb, sig = prefix .. '_signal', net = prefix .. '_signal_networks'})
    if ir.is_vector(operand) then
        op.shape = 'vector'
    end
end

--- @param ctx table
--- @param operation string
--- @param left table
--- @param right table
--- @param node CompilerAstNode
--- @param kind string?
--- @return table operand
function lowering.arithmetic(ctx, operation, left, right, node, kind)
    local op = ctx.new_op(kind or 'arithmetic', ir.pos(node))
    local cb = {operation = operation, output_signal = ir.zero}
    op.cb = cb
    set_operand(op, cb, 'first', left, node)
    set_operand(op, cb, 'second', right, node)
    return {source = 'op', op = op}
end

--- A constant combinator holding one signal.
--- @param ctx table
--- @param value integer
--- @param node CompilerAstNode?
--- @return table operand
local function new_constant_op(ctx, value, node)
    local op = ctx.new_op('constant', ir.pos(node))
    op.cb = {value = value}
    return {source = 'op', op = op}
end

--- @param ctx table
--- @param operand table
--- @param node CompilerAstNode?
--- @return table operand an operand that is not a constant
local function materialize(ctx, operand, node)
    if operand.source == 'constant' then
        return new_constant_op(ctx, operand.value, node)
    end
    return operand
end

--- `each + 0 -> out` (or `x + 0 -> out`): turns a vector into its sum, or renames a value.
--- @param ctx table
--- @param operand table
--- @param node CompilerAstNode?
--- @return table operand
local function new_rename(ctx, operand, node)
    return lowering.arithmetic(ctx, '+', operand, {source = 'constant', value = 0}, node, 'rename')
end

--- @param conditions DeciderCombinatorCondition[]
--- @return DeciderCombinatorCondition[]
local function copy_conditions(conditions)
    local copies = {}
    for index, condition in ipairs(conditions) do
        local copy = {}
        for key, value in pairs(condition) do
            copy[key] = value
        end
        copies[index] = copy
    end
    return copies
end

--- @param ctx table
--- @param node CompilerAstNode
--- @param root boolean?
--- @param out_hint SignalID?
--- @return table operand
local function lower_decider(ctx, node, root, out_hint)
    local result = decider_codegen(node)
    local pos = ir.pos(node)

    --- @param signal SignalID
    --- @param networks CircuitNetworkSelection?
    --- @return table?
    local function operand_for(signal, networks)
        if signal.type == 'unrealized' then
            local info = result.signals[signal.name]
            local operand = lower(ctx, info.node)
            return materialize(ctx, operand, info.node)
        end
        if networks and networks.red == false and networks.green == false then
            return nil
        end
        return {source = 'external', signal = signal, networks = ir.networks(networks)}
    end

    if #result.outputs == 0 then
        result.outputs[1] = {signal = ir.zero, copy_count_from_input = false, constant = 1}
    end

    local raw = false           -- some output carries signals of its own: needs a dedicated net
    local scalar_copy = false   -- a scalar is copied (a name that is not the value's): needs a rename
    local explicit = false      -- output(sig, constant)
    --- @type table<string, SignalID>
    local targets = {}
    local target_count = 0

    local function add_target(signal)
        local key = signals.key(signal)
        if not targets[key] then
            targets[key] = signal
            target_count = target_count + 1
        end
    end

    --- Is this output a copy of a vector (`each` or a vector op)? Returns the operand's key if so.
    --- @param out DeciderCombinatorOutput
    --- @return string?
    local function vector_copy_key(out)
        if not out.copy_count_from_input or not out.signal then
            return nil
        end
        local operand = operand_for(out.signal, out.networks)
        if operand and ir.is_vector(operand) then
            return ir.read_key(operand)
        end
        return nil
    end

    --- @param conditions DeciderCombinatorCondition[]
    local function uses_each(conditions)
        for _, condition in ipairs(conditions) do
            for _, key in ipairs({'first_signal', 'second_signal'}) do
                local signal = condition[key]
                if signal and signal.type == 'virtual' and signal.name == 'signal-each' then
                    return true
                end
            end
        end
        return false
    end

    --- Builds one decider combinator.
    --- @return table op
    local function build(conditions, outputs, else_outputs)
        local op = ctx.new_op('decider', pos)

        --- @return table? operand
        local function add_read(tbl, sig, net)
            local signal = tbl[sig]
            if not signal then
                return nil
            end
            local operand = operand_for(signal, tbl[net])
            if operand then
                if operand.networks then
                    tbl[net] = operand.networks
                end
                ir.add_read(op, operand, {tbl = tbl, sig = sig, net = net})
            end
            return operand
        end

        for _, condition in ipairs(conditions) do
            add_read(condition, 'first_signal', 'first_signal_networks')
            add_read(condition, 'second_signal', 'second_signal_networks')
        end

        --- @type table<DeciderCombinatorOutput, true>
        local own = {}
        --- @type table[]
        local each_copies = {}

        for _, list in ipairs({outputs, else_outputs}) do
            for _, out in ipairs(list) do
                if out.copy_count_from_input then
                    raw = true
                    local operand = add_read(out, 'signal', 'networks')
                    if operand then
                        -- vectors carry the real names of their signals and stay vectors; scalars do not
                        local vector
                        if operand.source == 'op' then
                            vector = operand.op.shape == 'vector'
                        else
                            vector = signals.is_wildcard(operand.signal)
                        end
                        if not vector then
                            scalar_copy = true
                        elseif operand.source == 'op' or operand.signal.name == 'signal-each' then
                            each_copies[#each_copies + 1] = operand
                        end
                    end
                    local target = result.rename_targets[out]
                    if target then
                        scalar_copy = true
                        add_target(target)
                    end
                elseif out.constant ~= nil and not result.explicit_outputs[out] then
                    own[out] = true
                else
                    raw = true
                    explicit = true
                    add_target(out.signal)
                end
            end
        end

        -- Measured in game: an `each` copy output only emits when some condition uses `each`. Without
        -- one, add the always-true `each >= INT_MIN` to every AND group of the conditions. (The split
        -- below makes sure such a decider has nothing else to output and a single vector source.)
        if #each_copies > 0 and not uses_each(conditions) then
            local operand = each_copies[1]
            local extended = {}
            local function close_group()
                local condition = {
                    first_signal = operand.signal or ir.each,
                    comparator = '≥',
                    constant = -2147483648,
                    compare_type = 'and',
                }
                ir.add_read(op, operand, {tbl = condition, sig = 'first_signal', net = 'first_signal_networks'})
                extended[#extended + 1] = condition
            end
            for index, condition in ipairs(conditions) do
                if index > 1 and condition.compare_type == 'or' then
                    close_group()
                end
                extended[#extended + 1] = condition
            end
            close_group()
            conditions = extended
        end

        op.cb = {
            conditions = conditions,
            outputs = outputs,
            else_outputs = else_outputs,
        }
        op.own = own
        return op
    end

    -- Conditions with `each` are evaluated per signal: a constant (or any non-each) output would be
    -- emitted once per signal (measured: `A > 0 ? each*2 : 5` gives 5 * N), and only one vector can be
    -- evaluated. So when `each` has to be injected, every kind of output gets a combinator of its own
    -- that repeats the condition. Then and else are exclusive, so the parts sum on one output net.
    --- @type {key: string, then_outputs: table[], else_outputs: table[]}[]
    local vector_parts = {}
    local vector_part_by_key = {}
    local other_then, other_else = {}, {}
    local vector_count = 0
    for _, branch in ipairs({'then', 'else'}) do
        for _, out in ipairs(branch == 'then' and result.outputs or result.else_outputs) do
            local key = vector_copy_key(out)
            if key then
                vector_count = vector_count + 1
                local part = vector_part_by_key[key]
                if not part then
                    part = {key = key, then_outputs = {}, else_outputs = {}}
                    vector_part_by_key[key] = part
                    vector_parts[#vector_parts + 1] = part
                end
                table.insert(branch == 'then' and part.then_outputs or part.else_outputs, out)
            else
                table.insert(branch == 'then' and other_then or other_else, out)
            end
        end
    end

    local split = vector_count > 0 and not uses_each(result.conditions)
        and (#other_then + #other_else > 0 or #vector_parts > 1)

    local op
    if split then
        --- @type table[]
        local members = {}
        for _, part in ipairs(vector_parts) do
            members[#members + 1] = build(copy_conditions(result.conditions), part.then_outputs, part.else_outputs)
        end
        if #other_then + #other_else > 0 then
            members[#members + 1] = build(copy_conditions(result.conditions), other_then, other_else)
        end
        local group = {members = members}
        for _, member in ipairs(members) do
            member.group = group
            member.shape = 'vector' -- private net, shared by the group
        end
        op = members[1]
        raw = true
    else
        op = build(result.conditions, result.outputs, result.else_outputs)
    end

    if not raw then
        return {source = 'op', op = op}
    end

    op.shape = 'vector'

    -- A scalar result is reduced to one signal: signal-0 or the output() signal. A vector result (only
    -- vector copies) is kept as it is, at the root and in vector contexts. output(sig, constant) names
    -- the signal itself, so it is only reduced when the value is used by another combinator.
    local reduce
    if root then
        reduce = scalar_copy or out_hint ~= nil
    else
        reduce = scalar_copy or explicit
    end
    if not reduce then
        return {source = 'op', op = op}
    end

    if root and target_count > 1 then
        fail('output() with different signals in one expression is not supported', node)
    end
    local target = next(targets) and targets[next(targets)] or nil
    local reduced = new_rename(ctx, {source = 'op', op = op}, node)
    reduced.op.shape = 'scalar'
    reduced.op.rename_target = root and (target or out_hint) or nil
    return reduced
end

--- @param ctx table
--- @param node CompilerAstNode
--- @return boolean
local function is_decider_node(node)
    if node.kind == 'conditional' then
        return true
    end
    if node.kind == 'intrinsic' then
        return false
    end
    if node.kind == 'unary' then
        return node.op == '!'
    end
    if node.kind == 'binary' then
        return utils.arithmetic_combinator_op[node.op] == nil
    end
    return node.kind == 'boolean' or node.type == 'boolean'
end

local node_lowerers = {}

function node_lowerers.integer(ctx, node)
    return {source = 'constant', value = node.value}
end

function node_lowerers.boolean(ctx, node)
    return {source = 'constant', value = node.value and 1 or 0}
end

function node_lowerers.signal(ctx, node)
    return {source = 'external', signal = node.signal, networks = ir.networks(nil)}
end

local function leftover(ctx, node)
    fail(('Unresolved %s'):format(node.kind), node)
end
node_lowerers.identifier = leftover
node_lowerers.call = leftover
node_lowerers.tag = leftover

function node_lowerers.unary(ctx, node)
    if node.op == '+' then
        return lower(ctx, node.operand)
    elseif node.op == '-' then
        return lowering.arithmetic(ctx, '-', {source = 'constant', value = 0}, lower(ctx, node.operand), node)
    elseif node.op == '~' then
        return lowering.arithmetic(ctx, 'XOR', lower(ctx, node.operand), {source = 'constant', value = -1}, node)
    end
    fail(('Unsupported unary operator %s'):format(node.op), node)
end

function node_lowerers.binary(ctx, node)
    local operation = utils.arithmetic_combinator_op[node.op]
    if not operation then
        fail(('Unsupported binary operator %s'):format(node.op), node)
    end
    return lowering.arithmetic(ctx, operation, lower(ctx, node.left), lower(ctx, node.right), node)
end

function node_lowerers.intrinsic(ctx, node)
    local name = node.name
    if name == 'red' or name == 'green' or name == 'input' then
        local signal = node.arguments[1]
        return {
            source = 'external',
            signal = signal.signal,
            networks = {red = name ~= 'green', green = name ~= 'red'},
        }
    elseif name == 'pow' then
        return lowering.arithmetic(ctx, '^', lower(ctx, node.arguments[1]), lower(ctx, node.arguments[2]), node)
    elseif variadic_arithmetic[name] then
        local info = variadic_arithmetic[name]
        --- @type table[]
        local level = {}
        for _, argument in ipairs(node.arguments) do
            level[#level + 1] = lower(ctx, argument)
        end
        if #level == 0 then
            return {source = 'constant', value = info.identity}
        end
        -- balanced tree: keeps the latency logarithmic
        while #level > 1 do
            local next_level = {}
            for i = 1, #level - 1, 2 do
                next_level[#next_level + 1] = lowering.arithmetic(ctx, info.operation, level[i], level[i + 1], node)
            end
            if #level % 2 == 1 then
                next_level[#next_level + 1] = level[#level]
            end
            level = next_level
        end
        return level[1]
    elseif name == 'output' then
        fail('output() is only valid at the root of an expression or as a ?: branch', node)
    end

    local fn = intrinsic_lowerers[name]
    if fn then
        return fn(ctx, node)
    end
    fail(('Unsupported intrinsic %s'):format(name), node)
end

--- @param ctx table
--- @param node CompilerAstNode
--- @return table operand
function lower(ctx, node)
    local memo = ctx.memo[node]
    if memo then
        return memo
    end

    local original = node
    node = expand_boolean_intrinsic(node)

    if ctx.in_progress[node] then
        fail('Unsupported expression', node)
    end
    ctx.in_progress[node] = true

    local operand
    if is_decider_node(node) and node.kind ~= 'boolean' then
        operand = lower_decider(ctx, node)
    else
        local fn = node_lowerers[node.kind]
        if not fn then
            fail(('Unexpected node kind %s'):format(tostring(node.kind)), node)
        end
        operand = fn(ctx, node)
    end

    if operand.source == 'op' and operand.op.shape == 'scalar' and op_kinds.get(operand.op.kind).fixed_output then
        -- the combinator cannot choose its output signal: move the value onto the bus by a rename
        operand = new_rename(ctx, operand, node)
    end

    ctx.in_progress[node] = nil
    ctx.memo[original] = operand
    return operand
end

--- @param ctx table
--- @param node CompilerAstNode
--- @return table operand
function lowering.lower(ctx, node)
    return lower(ctx, node)
end

--- Lowers the whole expression. Returns the root op and the signal the result is reported on.
--- @param ctx table
--- @param ast CompilerAstNode
--- @return table root
--- @return SignalID[] root_signals signals the root output may use (excluded from the temporary pool)
function lowering.lower_root(ctx, ast)
    --- @type SignalID?
    local hint
    local node = ast
    if node.kind == 'intrinsic' and node.name == 'output' then
        hint = node.arguments[1].signal
        node = node.arguments[2]
    end

    node = expand_boolean_intrinsic(node)

    local operand
    if is_decider_node(node) and node.kind ~= 'boolean' then
        operand = lower_decider(ctx, node, true, hint)
    else
        operand = lower(ctx, node)
    end

    local default = hint or ir.zero
    local root

    if operand.source == 'constant' then
        root = new_constant_op(ctx, operand.value, node).op
        root.out_signal = default
    elseif operand.source == 'external' then
        local renamed = new_rename(ctx, operand, node)
        root = renamed.op
        root.out_signal = default
        if hint then
            root.shape = 'scalar'
        end
    else
        root = operand.op
        local kind = op_kinds.get(root.kind)
        if kind.fixed_output and root.shape == 'scalar' then
            root = new_rename(ctx, operand, node).op
        end
        if root.shape == 'vector' then
            if root.rename_target or hint then
                if op_kinds.get(root.kind).combinator == 'arithmetic_combinator' and hint then
                    -- an arithmetic combinator sums its `each` results into a specific output signal
                    root.shape = 'scalar'
                    root.out_signal = hint
                elseif hint then
                    root = new_rename(ctx, {source = 'op', op = root}, node).op
                    root.shape = 'scalar'
                    root.out_signal = hint
                end
            end
        end
        if root.shape == 'scalar' then
            root.out_signal = root.rename_target or root.out_signal or default
        end
    end

    root.placement = 'port'
    ctx.root = root

    local reserved = {default}
    if root.out_signal then
        reserved[#reserved + 1] = root.out_signal
    end
    reserved[#reserved + 1] = ir.zero
    return root, reserved
end

return lowering
