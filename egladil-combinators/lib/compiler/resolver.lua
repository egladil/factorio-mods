
local utils = require('lib.compiler.utils')

local visitor = table.deep_copy(require('lib.compiler.visitor'))

--- @param valid_operands table<string, table<string, boolean>>
local function create_valid_operands_msg(valid_operands)
    --- @type table<string, string>
    local valid_operands_msg = {}

    for op, valid in pairs(valid_operands) do
        local types = table.reduce(valid, function(arr, v, k)
            table.insert(arr, k)
            return arr
        end, {})
        table.sort(types)
        valid_operands_msg[op] = table.concat(types, ' or ')
    end

    return valid_operands_msg
end

local valid_unary_operands = {
    ['+'] = {number=true,signal=true},
    ['-'] = {number=true,signal=true},
    ['~'] = {number=true,signal=true},
    ['!'] = {boolean=true},
}

local valid_binary_operands = {
    ['+'] = {number=true,signal=true},
    ['-'] = {number=true,signal=true},
    ['*'] = {number=true,signal=true},
    ['/'] = {number=true,signal=true},
    ['%'] = {number=true,signal=true},
    ['<<'] = {number=true,signal=true},
    ['>>'] = {number=true,signal=true},
    ['&'] = {number=true,signal=true},
    ['|'] = {number=true,signal=true},
    ['^'] = {number=true,signal=true},
    ['=='] = {number=true,signal=true,boolean=true},
    ['!='] = {number=true,signal=true,boolean=true},
    ['<'] = {number=true,signal=true},
    ['<='] = {number=true,signal=true},
    ['>'] = {number=true,signal=true},
    ['>='] = {number=true,signal=true},
    ['&&'] = {boolean=true},
    ['||'] = {boolean=true},
}

local valid_intrinsic_operands = {
    ['red'] = {signal=true},
    ['green'] = {signal=true},
    ['input'] = {signal=true},
    ['pow'] = {number=true,signal=true},
    ['sum'] = {number=true,signal=true},
    ['prod'] = {number=true,signal=true},
    ['and'] = {number=true,signal=true,boolean=true},
    ['or'] = {number=true,signal=true,boolean=true},
    ['xor'] = {number=true,signal=true,boolean=true},
}

local valid_unary_operands_msg = create_valid_operands_msg(valid_unary_operands)
local valid_binary_operands_msg = create_valid_operands_msg(valid_binary_operands)
local valid_intrinsic_operands_msg = create_valid_operands_msg(valid_intrinsic_operands)

function visitor.visit_signal(self, node) --[[@diagnostic disable-line]]
    local signal = node.signal

    local entry = utils.signal_to_entry[signal.type]
    if not entry then
        error({
            message = ('Invalid signal type: %s'):format(signal.type),
            pos = node.pos.main,
        })
    end

    local prototype = prototypes[entry.key][signal.name]
    if not prototype then
        error({
            message = ('Unknown signal: %s:%s'):format(signal.type, signal.name),
            pos = node.pos.main,
        })
    end

    local quality = signal.quality
    if quality and not prototypes.quality[quality] then
        error({
            message = ('Unknown quality: %s'):format(signal.quality),
            pos = node.pos.main,
        })
    end

    return node
end

function visitor.visit_identifier(self, node) --[[@diagnostic disable-line]]
    if node.name == 'true' or node.name == 'false' then
        return self:visit_boolean(utils.make_boolean(node.name == 'true', node.pos))
    end

    for _,entry in pairs(utils.signal_search_order) do
        local prototype = prototypes[entry.key][node.name]
        if prototype then
            return self:visit_signal({
                kind = 'signal',
                type = 'signal',
                signal = {
                    type = entry.type,
                    name = node.name,
                },
                pos = node.pos,
            })
        end
    end

    error({
        message = ('Unknown identifier: %s'):format(node.name),
        pos = node.pos.main,
    })
end

function visitor.visit_tag(self, node) --[[@diagnostic disable-line]]
    if node.name == 'space-age' then
        return self:visit_boolean(utils.make_boolean(script.feature_flags.space_travel, node.pos))
    end

    local entry = utils.tag_to_signal_entry[node.name]
    if not entry then
        error({
            message = ('Unsupported tag type: %s'):format(node.name),
            pos = node.pos.main,
        })
    end

    local prototype = prototypes[entry.key][node.value]
    if not prototype then
        error({
            message = ('Unknown signal: %s:%s'):format(entry.type, node.value),
            pos = node.pos.main,
        })
    end

    return self:visit_signal({
        kind = 'signal',
        type = 'signal',
        signal = {
            type = entry.type,
            name = node.value,
            quality = node.quality,
        },
        pos = node.pos,
    })
end

--- @param op string
--- @param left CompilerAstNode
--- @param right CompilerAstNode
--- @param operator string?
local function check_type_compatibility(op, left, right, operator)
    operator = operator or 'operator'
    if left.type == 'boolean' and right.type ~= 'boolean' then
        error({
            message = ('Wrong type for %s %s: expected boolean, found %s'):format(operator, op, right.type or 'unknown'),
            pos = left.pos.extended,
        })
    elseif right.type == 'boolean' and left.type ~= 'boolean' then
        error({
            message = ('Wrong type for %s %s: expected boolean, found %s'):format(operator, op, left.type or 'unknown'),
            pos = right.pos.extended,
        })
    elseif not left.type then
        error({
            message = ('Wrong type for %s %s: expected boolean or number or signal, found unknown'):format(operator, op),
            pos = left.pos.extended,
        })
    elseif not right.type then
        error({
            message = ('Wrong type for %s %s: expected boolean or number or signal, found unknown'):format(operator, op),
            pos = right.pos.extended,
        })
    end
end

local wire_intrinsic_source = {
    red = true,
    green = true,
    input = true,
}

--- @param visitor CompilerAstVisitor
--- @param node CompilerAstNodeCall
local function visit_wire_resolver(visitor, node)
    assert(wire_intrinsic_source[node.name])

    if #node.arguments ~= 1 then
        error({
            message = ('Wrong number of arguments for %s: expected 1, found %d'):format(node.name, #node.arguments),
            pos = node.pos.inclusive,
        })
    end

    local signal = node.arguments[1]
    if signal.kind ~= 'signal' then
        error({
            message = ('Expected signal, found %s'):format(node.kind),
            pos = signal.pos.extended,
        })
    end

    return visitor:visit_intrinsic({
        kind = 'intrinsic',
        type = 'number',
        name = node.name,
        arguments = {signal},
        pos = node.pos,
    })
end

--- @param visitor CompilerAstVisitor
--- @param node CompilerAstNodeCall
local function visit_output_resolver(visitor, node)
    if #node.arguments ~= 2 then
        error({
            message = ('Wrong number of arguments for %s: expected 1, found %d'):format(node.name, #node.arguments),
            pos = node.pos.inclusive,
        })
    end

    local signal = node.arguments[1]
    if signal.type ~= 'signal' then
        error({
            message = ('Wrong type for argument 1 for %s: expected signal, found %s'):format(node.name, signal.type),
            pos = signal.pos.extended,
        })
    end

    local value = node.arguments[2]
    if value.type ~= 'number' and value.type ~= 'signal' then
        error({
            message = ('Wrong type for argument 2 for %s: expected number or signal, found %s'):format(node.name, value.type),
            pos = signal.pos.extended,
        })
    end

    return visitor:visit_intrinsic({
        kind = 'intrinsic',
        type = 'signal',
        name = node.name,
        arguments = {signal, value},
        pos = node.pos,
    })
end

--- @param visitor CompilerAstVisitor
--- @param node CompilerAstNodeCall
--- @param args integer?
local function visit_intrinsic_resolver(visitor, node, args)
    local count = #node.arguments
    if args and count ~= args then
        error({
            message = ('Wrong number of arguments for %s: expected %d, found %d'):format(node.name, args, #node.arguments),
            pos = node.pos.inclusive,
        })
    end

    --- @type CompilerAstNode
    local first_arg
    if count > 0 then
        local valid_types = valid_intrinsic_operands[node.name]
        local valid_type_msg = valid_intrinsic_operands_msg[node.name]

        if not valid_types or not valid_type_msg then
            error({
                message = ('Unknown intrinsic %s'):format(node.name),
                pos = node.pos.main,
            })
        end

        first_arg = node.arguments[1]
        if not valid_types[first_arg.type] then
            error({
                message = ('Wrong type for argument 1 for %s: expected %s, found %s'):format(node.name, valid_type_msg, first_arg.type or 'unknown'),
                pos = first_arg.pos.extended,
            })
        end
    end

    for i=2,count do
        check_type_compatibility(node.name, first_arg, node.arguments[i], ('argument %d for'):format(i))
    end

    local type
    if first_arg and first_arg.type == 'boolean' then
        type = 'boolean'
    else
        type = 'number'
    end

    return visitor:visit_intrinsic({
        kind = 'intrinsic',
        type = type,
        name = node.name,
        arguments = table.shallow_copy(node.arguments),
        pos = node.pos,
    })
end

local intrinisc_resolvers = {
    red = visit_wire_resolver,
    green = visit_wire_resolver,
    input = visit_wire_resolver,
    output = visit_output_resolver,
    pow = function(visitor, node) return visit_intrinsic_resolver(visitor, node, 2) end,
    sum = visit_intrinsic_resolver,
    prod = visit_intrinsic_resolver,
    ['and'] = visit_intrinsic_resolver,
    ['or'] = visit_intrinsic_resolver,
    ['xor'] = visit_intrinsic_resolver,
}

local default_visit_call = visitor.visit_call
function visitor.visit_call(self, node) --[[@diagnostic disable-line]]
    node = default_visit_call(self, node) --[[@as CompilerAstNodeCall]]

    local intrinisc_resolver = intrinisc_resolvers[node.name]
    if intrinisc_resolver then
        return intrinisc_resolver(self, node)
    end

    error({
        message = ('Unknown identifier: %s'):format(node.name),
        pos = node.pos.main,
    })
end

local default_visit_unary = visitor.visit_unary
function visitor.visit_unary(self, node) --[[@diagnostic disable-line]]
    node = default_visit_unary(self, node) --[[@as CompilerAstNodeUnary]]

    local valid_types = valid_unary_operands[node.op]
    local valid_type_msg = valid_unary_operands_msg[node.op]
    if not valid_types or not valid_type_msg then
        error({
            message = ('Unknown unary operator %s'):format(node.op),
            pos = node.pos.main,
        })
    end

    local operand = node.operand
    if not valid_types[operand.type] then
        error({
            message = ('Wrong type for operator %s: expected %s, found %s'):format(node.op, valid_type_msg, operand.type or 'unknown'),
            pos = operand.pos.extended,
        })
    end

    return node
end

local default_visit_binary = visitor.visit_binary
function visitor.visit_binary(self, node) --[[@diagnostic disable-line]]
    node = default_visit_binary(self, node) --[[@as CompilerAstNodeBinary]]

    local left = node.left
    local right = node.right

    local valid_types = valid_binary_operands[node.op]
    local valid_type_msg = valid_binary_operands_msg[node.op]
    if not valid_types or not valid_type_msg then
        error({
            message = ('Unknown binary operator %s'):format(node.op),
            pos = node.pos.main,
        })
    end

    if not valid_types[left.type] then
        error({
            message = ('Wrong type for operator %s: expected %s, found %s'):format(node.op, valid_type_msg, left.type or 'unknown'),
            pos = left.pos.extended,
        })
    elseif not valid_types[right.type] then
        error({
            message = ('Wrong type for operator %s: expected %s, found %s'):format(node.op, valid_type_msg, right.type or 'unknown'),
            pos = right.pos.extended,
        })
    end

    check_type_compatibility(node.op, left, right)

    return node
end

local default_visit_conditional = visitor.visit_conditional
function visitor.visit_conditional(self, node) --[[@diagnostic disable-line]]
    node = default_visit_conditional(self, node) --[[@as CompilerAstNodeConditional]]

    local condition = node.condition
    local then_branch = node.then_branch
    local else_branch = node.else_branch

    if condition.type ~= 'boolean' then
        error({
            message = ('Wrong type for operator ?:: expected boolean, found %s'):format(condition.type or 'unknown'),
            pos = condition.pos.extended,
        })
    end

    check_type_compatibility('?:', then_branch, else_branch)

    if not node.type then
        local type = then_branch.type
        if type == 'signal' then
            type = 'number'
        end

        --- @type CompilerAstNodeConditional
        return {
            kind = node.kind,
            type = type,
            condition = condition,
            then_branch = then_branch,
            else_branch= else_branch,
            pos = node.pos,
        }
    end

    return node
end

return visitor
