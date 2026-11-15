
local utils = require('lib.compiler.utils')

local visitor = table.deep_copy(require('lib.compiler.visitor'))

--- @param left CompilerAstNode
--- @param right CompilerAstNode
--- @return CompilerAstNodeInteger?, CompilerAstNode?
local function sort_integer_operands(left, right)
    if left.kind == 'integer' then
        return left, right
    elseif right.kind == 'integer' then
        return right, left
    end

    return nil, nil
end

--- @param left CompilerAstNode
--- @param right CompilerAstNode
--- @return CompilerAstNodeBoolean?, CompilerAstNode?
local function sort_boolean_operands(left, right)
    if left.kind == 'boolean' then
        return left, right
    elseif right.kind == 'boolean' then
        return right, left
    end

    return nil, nil
end


--- @param node CompilerAstNode
--- @param pos CompilerPosition
local function copy_and_set_pos(node, pos)
    node = table.shallow_copy(node)
    node.pos = table.shallow_copy(node.pos)
    node.pos.inclusive = table.shallow_copy(pos.inclusive)
    node.pos.extended = table.shallow_copy(pos.extended)
    return node
end

local evaluate_unary_integer = {
    ['+'] = function(operand, pos) --[[@param operand CompilerAstNodeInteger]] --[[@param  pos CompilerPosition]]
        return utils.make_integer(operand.value, pos)
    end,
    ['-'] = function(operand, pos) --[[@param operand CompilerAstNodeInteger]] --[[@param  pos CompilerPosition]]
        return utils.make_integer(-operand.value, pos)
    end,
    ['~'] = function(operand, pos) --[[@param operand CompilerAstNodeInteger]] --[[@param  pos CompilerPosition]]
        return utils.make_integer(bit32.bnot(operand.value), pos)
    end,
}

local evaluate_unary_boolean = {
    ['!'] = function(operand, pos) --[[@param operand CompilerAstNodeBoolean]] --[[@param  pos CompilerPosition]]
        return utils.make_boolean(not operand.value, pos)
    end,
}

local evaluate_binary_integer = {
    ['+'] = function(lhs, rhs, pos) --[[@param lhs CompilerAstNodeInteger]] --[[@param rhs CompilerAstNodeInteger]] --[[@param  pos CompilerPosition]]
        return utils.make_integer(lhs.value +  rhs.value, pos)
    end,
    ['-'] = function(lhs, rhs, pos) --[[@param lhs CompilerAstNodeInteger]] --[[@param rhs CompilerAstNodeInteger]] --[[@param  pos CompilerPosition]]
        return utils.make_integer(lhs.value -  rhs.value, pos)
    end,
    ['*'] = function(lhs, rhs, pos) --[[@param lhs CompilerAstNodeInteger]] --[[@param rhs CompilerAstNodeInteger]] --[[@param  pos CompilerPosition]]
        return utils.make_integer(lhs.value *  rhs.value, pos)
    end,
    ['/'] = function(lhs, rhs, pos) --[[@param lhs CompilerAstNodeInteger]] --[[@param rhs CompilerAstNodeInteger]] --[[@param  pos CompilerPosition]]
        return utils.make_integer(lhs.value /  rhs.value, pos)
    end,
    ['%'] = function(lhs, rhs, pos) --[[@param lhs CompilerAstNodeInteger]] --[[@param rhs CompilerAstNodeInteger]] --[[@param  pos CompilerPosition]]
        return utils.make_integer(lhs.value %  rhs.value, pos)
    end,
    ['<<'] = function(lhs, rhs, pos) --[[@param lhs CompilerAstNodeInteger]] --[[@param rhs CompilerAstNodeInteger]] --[[@param  pos CompilerPosition]]
        return utils.make_integer(bit32.lshift(lhs.value,  rhs.value), pos)
    end,
    ['>>'] = function(lhs, rhs, pos) --[[@param lhs CompilerAstNodeInteger]] --[[@param rhs CompilerAstNodeInteger]] --[[@param  pos CompilerPosition]]
        return utils.make_integer(bit32.arshift(lhs.value,  rhs.value), pos)
    end,
    ['&'] = function(lhs, rhs, pos) --[[@param lhs CompilerAstNodeInteger]] --[[@param rhs CompilerAstNodeInteger]] --[[@param  pos CompilerPosition]]
        return utils.make_integer(bit32.band(lhs.value,  rhs.value), pos)
    end,
    ['|'] = function(lhs, rhs, pos) --[[@param lhs CompilerAstNodeInteger]] --[[@param rhs CompilerAstNodeInteger]] --[[@param  pos CompilerPosition]]
        return utils.make_integer(bit32.bor(lhs.value,  rhs.value), pos)
    end,
    ['^'] = function(lhs, rhs, pos) --[[@param lhs CompilerAstNodeInteger]] --[[@param rhs CompilerAstNodeInteger]] --[[@param  pos CompilerPosition]]
        return utils.make_integer(bit32.bxor(lhs.value,  rhs.value), pos)
    end,
    ['=='] = function(lhs, rhs, pos) --[[@param lhs CompilerAstNodeInteger]] --[[@param rhs CompilerAstNodeInteger]] --[[@param  pos CompilerPosition]]
        return utils.make_boolean(lhs.value ==  rhs.value, pos)
    end,
    ['!='] = function(lhs, rhs, pos) --[[@param lhs CompilerAstNodeInteger]] --[[@param rhs CompilerAstNodeInteger]] --[[@param  pos CompilerPosition]]
        return utils.make_boolean(lhs.value ~=  rhs.value, pos)
    end,
    ['<'] = function(lhs, rhs, pos) --[[@param lhs CompilerAstNodeInteger]] --[[@param rhs CompilerAstNodeInteger]] --[[@param  pos CompilerPosition]]
        return utils.make_boolean(lhs.value <  rhs.value, pos)
    end,
    ['<='] = function(lhs, rhs, pos) --[[@param lhs CompilerAstNodeInteger]] --[[@param rhs CompilerAstNodeInteger]] --[[@param  pos CompilerPosition]]
        return utils.make_boolean(lhs.value <=  rhs.value, pos)
    end,
    ['>'] = function(lhs, rhs, pos) --[[@param lhs CompilerAstNodeInteger]] --[[@param rhs CompilerAstNodeInteger]] --[[@param  pos CompilerPosition]]
        return utils.make_boolean(lhs.value >  rhs.value, pos)
    end,
    ['>='] = function(lhs, rhs, pos) --[[@param lhs CompilerAstNodeInteger]] --[[@param rhs CompilerAstNodeInteger]] --[[@param  pos CompilerPosition]]
        return utils.make_boolean(lhs.value >= rhs.value, pos)
    end,
}

local evaluate_binary_boolean = {
    ['=='] = function(lhs, rhs, pos) --[[@param lhs CompilerAstNodeBoolean]] --[[@param rhs CompilerAstNodeBoolean]] --[[@param  pos CompilerPosition]]
        return utils.make_boolean(lhs.value == rhs.value, pos)
    end,
    ['!='] = function(lhs, rhs, pos) --[[@param lhs CompilerAstNodeBoolean]] --[[@param rhs CompilerAstNodeBoolean]] --[[@param  pos CompilerPosition]]
        return utils.make_boolean(lhs.value ~= rhs.value, pos)
    end,
    ['&&'] = function(lhs, rhs, pos) --[[@param lhs CompilerAstNodeBoolean]] --[[@param rhs CompilerAstNodeBoolean]] --[[@param  pos CompilerPosition]]
        return utils.make_boolean(lhs.value and rhs.value, pos)
    end,
    ['||'] = function(lhs, rhs, pos) --[[@param lhs CompilerAstNodeBoolean]] --[[@param rhs CompilerAstNodeBoolean]] --[[@param  pos CompilerPosition]]
        return utils.make_boolean(lhs.value or rhs.value, pos)
    end,
}

--- @param node CompilerAstNodeBinary
--- @param compare integer
local function simple_binary_integer_identity(node, compare)
    local constant, value = sort_integer_operands(node.left, node.right)

    if constant and value and constant.value == compare then
        return copy_and_set_pos(value, node.pos)
    else
        return node
    end
end

--- @param node CompilerAstNodeBinary
local function comparison_binary_integer_identity(node)
    local signed_max = 2147483647
    local signed_min = -2147483648

    local op = node.op
    local left = node.left
    local right = node.right
    if op == '<' then
        if left.kind == 'integer' then
            if left.value == signed_max then
                return utils.make_boolean(false, node.pos)
            end
        elseif right.kind == 'integer' then
            if right.value == signed_min then
                return utils.make_boolean(false, node.pos)
            end
        elseif utils.compare_ast(left, right) then
            return utils.make_boolean(false, node.pos)
        end
    elseif op == '>' then
        if left.kind == 'integer' then
            if left.value == signed_min then
                return utils.make_boolean(false, node.pos)
            end
        elseif right.kind == 'integer' then
            if right.value == signed_max then
                return utils.make_boolean(false, node.pos)
            end
        elseif utils.compare_ast(left, right) then
            return utils.make_boolean(false, node.pos)
        end
    elseif op == '<=' then
        if left.kind == 'integer' then
            if left.value == signed_min then
                return utils.make_boolean(true, node.pos)
            end
        elseif right.kind == 'integer' then
            if right.value == signed_max then
                return utils.make_boolean(true, node.pos)
            end
        elseif utils.compare_ast(left, right) then
            return utils.make_boolean(true, node.pos)
        end
    elseif op == '>=' then
        if left.kind == 'integer' then
            if left.value == signed_max then
                return utils.make_boolean(true, node.pos)
            end
        elseif right.kind == 'integer' then
            if right.value == signed_min then
                return utils.make_boolean(true, node.pos)
            end
        elseif utils.compare_ast(left, right) then
            return utils.make_boolean(true, node.pos)
        end
    end

    return node
end


local reduce_binary_identity = {
    ['+'] = function(node) --[[@param node CompilerAstNodeBinary]]
        return simple_binary_integer_identity(node, 0)
    end,
    ['-'] = function(node) --[[@param node CompilerAstNodeBinary]]
        local left = node.left
        local right = node.right
        if right.kind == 'integer' then
            if right.value == 0 then
                return copy_and_set_pos(left, node.pos)
            end
        end
        if utils.compare_ast(left, right) then
            return utils.make_integer(0, node.pos)
        end
        return node
    end,
    ['*'] = function(node) --[[@param node CompilerAstNodeBinary]]
        return simple_binary_integer_identity(node, 1)
    end,
    ['/'] = function(node) --[[@param node CompilerAstNodeBinary]]
        local left = node.left
        local right = node.right
        if left.kind == 'integer' then
            if left.value == 0 then
                return copy_and_set_pos(right, node.pos)
            end
        end
        if right.kind == 'integer' then
            if right.value == 0 then
                return utils.make_integer(0, node.pos)
            elseif right.value == 1 then
                return copy_and_set_pos(left, node.pos)
            end
        end
        if utils.compare_ast(left, right) then
            return utils.make_integer(1, node.pos)
        end
        return node
    end,
    ['%'] = function(node) --[[@param node CompilerAstNodeBinary]]
        local left = node.left
        local right = node.right
        if right.kind == 'integer' then
            if right.value == 0 or right.value == 1 or right.value == -1 then
                return utils.make_integer(0, node.pos)
            end
        end
        if utils.compare_ast(left, right) then
            return utils.make_integer(0, node.pos)
        end
        return node
    end,
    ['<<'] = function(node) --[[@param node CompilerAstNodeBinary]]
        local left = node.left
        local right = node.right
        if left.kind == 'integer' then
            if left.value == 0 then
                return utils.make_integer(0, node.pos)
            end
        end
        if right.kind == 'integer' then
            if right.value == 0 then
                return copy_and_set_pos(left, node.pos)
            elseif right.value >= 32 then
                return utils.make_integer(0, node.pos)
            end
        end
        return node
    end,
    ['>>'] = function(node) --[[@param node CompilerAstNodeBinary]]
        local left = node.left
        local right = node.right
        if left.kind == 'integer' then
            if left.value == 0 then
                return utils.make_integer(0, node.pos)
            end
        end
        if right.kind == 'integer' then
            if right.value == 0 then
                return copy_and_set_pos(left, node.pos)
            end
        end
        return node
    end,
    ['&'] = function(node) --[[@param node CompilerAstNodeBinary]]
        local constant, value = sort_integer_operands(node.left, node.right)
        if constant and value then
            if constant.value == -1 then
                return copy_and_set_pos(value, node.pos)
            elseif constant.value == 0 then
                return utils.make_integer(0, node.pos)
            end
        end
        return node
    end,
    ['|'] = function(node) --[[@param node CompilerAstNodeBinary]]
        local constant, value = sort_integer_operands(node.left, node.right)
        if constant and value then
            if constant.value == -1 then
                return utils.make_integer(-1, node.pos)
            elseif constant.value == 0 then
                return copy_and_set_pos(value, node.pos)
            end
        end
        return node
    end,
    ['^'] = function(node) --[[@param node CompilerAstNodeBinary]]
        local constant, value = sort_integer_operands(node.left, node.right)
        if constant and value then
            if constant.value == 0 then
                return copy_and_set_pos(value, node.pos)
            end
        end
        if utils.compare_ast(node.left, node.right) then
            return utils.make_integer(0, node.pos)
        end
        return node
    end,
    ['=='] = function(node) --[[@param node CompilerAstNodeBinary]]
        if utils.compare_ast(node.left, node.right) then
            return utils.make_boolean(true, node.pos)
        end
        return node
    end,
    ['!='] = function(node) --[[@param node CompilerAstNodeBinary]]
        if utils.compare_ast(node.left, node.right) then
            return utils.make_boolean(false, node.pos)
        end
        return node
    end,
    ['<'] = function(node) --[[@param node CompilerAstNodeBinary]]
        return comparison_binary_integer_identity(node)
    end,
    ['>'] = function(node) --[[@param node CompilerAstNodeBinary]]
        return comparison_binary_integer_identity(node)
    end,
    ['<='] = function(node) --[[@param node CompilerAstNodeBinary]]
        return comparison_binary_integer_identity(node)
    end,
    ['>='] = function(node) --[[@param node CompilerAstNodeBinary]]
        return comparison_binary_integer_identity(node)
    end,
    ['&&'] = function(node) --[[@param node CompilerAstNodeBinary]]
        local constant, value = sort_boolean_operands(node.left, node.right)
        if constant and value then
            return constant.value and copy_and_set_pos(value, node.pos) or utils.make_boolean(false, node.pos)
        else
            return node
        end
    end,
    ['||'] = function(node) --[[@param node CompilerAstNodeBinary]]
        local constant, value = sort_boolean_operands(node.left, node.right)
        if constant and value then
            return constant.value and utils.make_boolean(true, node.pos) or copy_and_set_pos(value, node.pos)
        else
            return node
        end
    end,
}

local reduce_intrinsic = {
    pow = function(node) --[[@param node CompilerAstNodeIntrinsic]]
        local base = node.arguments[1]
        local exponent = node.arguments[2]

        if base.kind == 'integer' and exponent.kind == 'integer' then
            return utils.make_integer(math.pow(base.value, exponent.value), node.pos)
        elseif base.kind == 'integer' then
            if base.value == 0 then
                return utils.make_integer(0, node.pos)
            elseif base.value == 1 then
                return utils.make_integer(1, node.pos)
            end
        elseif exponent.kind == 'integer' then
            if exponent.value == 0 then
                return utils.make_integer(1, node.pos)
            elseif exponent.value == 1 then
                return copy_and_set_pos(base, node.pos)
            end
        end
        return node
    end,
}

local default_visit_intrinsic = visitor.visit_intrinsic
function visitor.visit_intrinsic(self, node) --[[@diagnostic disable-line]]
    node = default_visit_intrinsic(self, node) --[[@as CompilerAstNodeIntrinsic]]

    local reduce = reduce_intrinsic[node.name]
    if reduce then
        return reduce(node)
    end

    return node
end

local default_visit_unary = visitor.visit_unary
function visitor.visit_unary(self, node) --[[@diagnostic disable-line]]
    node = default_visit_unary(self, node) --[[@as CompilerAstNodeUnary]]

    local operand = node.operand
    if operand.kind == 'integer' then
        local eval = evaluate_unary_integer[node.op]
        if eval then
            return eval(operand, node.pos)
        end
    elseif operand.kind == 'boolean' then
        local eval = evaluate_unary_boolean[node.op]
        if eval then
            return eval(operand, node.pos)
        end
    end

    return node
end

local default_visit_binary = visitor.visit_binary
function visitor.visit_binary(self, node) --[[@diagnostic disable-line]]
    node = default_visit_binary(self, node) --[[@as CompilerAstNodeBinary]]

    local left = node.left
    local right = node.right
    if left.kind == 'integer' and right.kind == 'integer' then
        local eval = evaluate_binary_integer[node.op]
        if eval then
            return eval(left, right, node.pos)
        end
    elseif left.kind == 'boolean' and right.kind == 'boolean' then
        local eval = evaluate_binary_boolean[node.op]
        if eval then
            return eval(left, right, node.pos)
        end
    else
        local reduce = reduce_binary_identity[node.op]
        if reduce then
            return reduce(node)
        end
    end

    return node
end

local default_visit_conditional = visitor.visit_conditional
function visitor.visit_conditional(self, node) --[[@diagnostic disable-line]]
    node = default_visit_conditional(self, node) --[[@as CompilerAstNodeConditional]]

    local condition = node.condition
    if condition.kind == 'boolean' then
        local branch = condition.value and node.then_branch or node.else_branch
        return copy_and_set_pos(branch, node.pos)
    end

    return node
end

--- @type table<CompilerIntrinsic, {base: integer, reduce: fun(a: integer, b:integer): integer}>
local arithmetic_reduction_properties = {
    sum = {base = 0, reduce = function(a, b) return a + b end},
    prod = {base = 1, reduce = function(a, b) return a * b end},
    ['and'] = {base = -1, reduce = bit32.band},
    ['or'] = {base = 0, reduce = bit32.bor},
    ['xor'] = {base = 0, reduce = bit32.bxor},
}

--- @type table<CompilerIntrinsic, {base: boolean, reduce: fun(a: boolean, b:boolean): boolean}>
local boolean_reduction_properties = {
    ['and'] = {base = true, reduce = function(a, b) return a and b end},
    ['or'] = {base = false, reduce = function(a, b) return a or b end},
    ['xor'] = {base = false, reduce = function(a, b) return a ~= b end},
}

--- @generic T : integer|boolean
--- @param node CompilerAstNodeIntrinsic
--- @param properties {base: T, reduce: fun(a: T, b: T): T}
--- @param kind 'boolean'|'integer'
local function reduce_general_intrinsic(node, properties, kind)
    local base = properties.base
    local reduce = properties.reduce
    local args = {}
    local const = base
    local any_change = false
    local make_constant = (kind == 'integer' and utils.make_integer or utils.make_boolean)

    for _,arg in pairs(node.arguments) do
        if arg.kind == kind then
            const = reduce(const, arg.value) --[[@diagnostic disable-line]]
            any_change = true
        else
            table.insert(args, arg)
        end
    end

    if #args == 0 then
        return make_constant(const, node.pos)
    end

    if not any_change then
        return node
    end

    if const ~= base then
        table.insert(args, make_constant(const, node.pos))
    end

    node = utils.copy_node(node)
    node.arguments = args

    return node
end

local default_visit_intrinsic = visitor.visit_intrinsic
function visitor.visit_intrinsic(self, node) --[[@diagnostic disable-line]]
    node = default_visit_intrinsic(self, node) --[[@as CompilerAstNodeIntrinsic]]

    if node.type == 'number' then
        local properties = arithmetic_reduction_properties[node.name]
        if properties then
            return reduce_general_intrinsic(node, properties, 'integer')
        end
    elseif node.type == 'boolean' then
        local properties = boolean_reduction_properties[node.name]
        if properties then
            return reduce_general_intrinsic(node, properties, 'boolean')
        end
    elseif node.name == 'output' then
        local signal = node.arguments[1]
        if signal.kind == 'intrinsic' and signal.name == 'output' then
            node = utils.copy_node(node)
            node.arguments[1] = signal.arguments[1]
            return node
        end
    end

    return node
end

return visitor
