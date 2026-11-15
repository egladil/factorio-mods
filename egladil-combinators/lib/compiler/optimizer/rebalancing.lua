
local utils = require('lib.compiler.utils')
local visitor = table.deep_copy(require('lib.compiler.visitor'))

--- @type table<CompilerBinaryOperator, {main: CompilerBinaryOperator, inverse: CompilerBinaryOperator?, identity: integer|boolean}>
local operator_pairs = {
    ['+'] = {main = '+', inverse = '-', identity = 0},
    ['-'] = {main = '+', inverse = '-', identity = 0},
    ['*'] = {main = '*', identity = 1},
    ['&'] = {main = '&', identity = -1},
    ['|'] = {main = '|', identity = 0},
    ['^'] = {main = '^', identity = 0},
    ['&&'] = {main = '&&', identity = true},
    ['||'] = {main = '||', identity = false},
}

--- @param node CompilerNodeWithOperator
--- @param op_pair {main: CompilerBinaryOperator, inverse: CompilerBinaryOperator?, identity: integer|boolean}
local function rebuild_single(node, op_pair)
    if node.op == op_pair.main then
        return node.node
    end

    assert(op_pair.inverse)
    assert(node.op == op_pair.inverse)

    local binary = node.node
    if binary.kind == 'binary' then
        if binary.op == op_pair.main then
            binary = utils.copy_node(binary)
            binary.op = op_pair.inverse
            return binary
        elseif binary.op == op_pair.inverse then
            binary = utils.copy_node(binary)
            binary.op = op_pair.main
            return binary
        end
    end

    local type = (node.op == '!' and 'boolean' or 'number')

    local unary = utils.unary_ops[node.op]
    if unary then
        --- @type CompilerAstNodeUnary
        return {
            kind = 'unary',
            type = type,
            op = unary,
            operand = node.node,
            pos = node.node.pos,
        }
    else
        --- @type CompilerAstNodeBinary
        return {
            kind = 'binary',
            type = type,
            op = node.op,
            left = utils.make_constant(op_pair.identity, node.node.pos),
            right = node.node,
            pos = node.node.pos,
        }
    end
end

--- @param left CompilerNodeWithOperator
--- @param right CompilerNodeWithOperator
--- @param op_pair {main: CompilerBinaryOperator, inverse: CompilerBinaryOperator?, identity: integer|boolean}
--- @return CompilerNodeWithOperator
local function rebuild_binary(left, right, op_pair)
    local type = type(op_pair.identity)
    if left.op == op_pair.main then
        --- @type CompilerAstNodeBinary
        local node = {
            kind = 'binary',
            type = type, --[[@diagnostic disable-line]]
            op = right.op,
            left = left.node,
            right = right.node,
            pos = utils.inclusive_pos(left.node.pos, right.node.pos),
        }

        --- @type CompilerNodeWithOperator
        return {op = op_pair.main, node = node}
    elseif left.op == op_pair.inverse and right.op == op_pair.main then
        --- @type CompilerAstNodeBinary
        local node = {
            kind = 'binary',
            type = type, --[[@diagnostic disable-line]]
            op = left.op,
            left = right.node,
            right = left.node,
            pos = utils.inclusive_pos(left.node.pos, right.node.pos),
        }

        --- @type CompilerNodeWithOperator
        return {op = op_pair.main, node = node}
    else
        --- @type CompilerAstNodeBinary
        local node = {
            kind = 'binary',
            type = type, --[[@diagnostic disable-line]]
            op = right.op,
            left = rebuild_single(left, op_pair),
            right = right.node,
            pos = utils.inclusive_pos(left.node.pos, right.node.pos),
        }

        --- @type CompilerNodeWithOperator
        return {op = op_pair.main, node = node}
    end
end

--- @param flattened CompilerNodeWithOperator[]
--- @param op_pair {main: CompilerBinaryOperator, inverse: CompilerBinaryOperator?, identity: integer|boolean}
--- @return CompilerNodeWithOperator
local function rebuild_tree(flattened, op_pair)
    local count = #flattened
    assert(count > 0)

    if count == 1 then
        return flattened[1]
    elseif count == 2 then
        return rebuild_binary(flattened[1], flattened[2], op_pair)
    end

    --- @type CompilerNodeWithOperator[]
    local next_level = {}
    for i=1,count-1,2 do
        local node = rebuild_binary(flattened[i], flattened[i + 1], op_pair)
        table.insert(next_level, node)
    end

    if count % 2 == 1 then
        table.insert(next_level, flattened[count])
    end

    return rebuild_tree(next_level, op_pair)
end

local default_visit_binary = visitor.visit_binary
function visitor.visit_binary(self, node) --[[@diagnostic disable-line]]
    local op_pair = operator_pairs[node.op]
    if not op_pair then
        node = default_visit_binary(self, node) --[[@as CompilerAstNodeBinary]]
        return node
    end

    if node.type ~= type(op_pair.identity) then
        node = default_visit_binary(self, node) --[[@as CompilerAstNodeBinary]]
        return node
    end


    local flattened = utils.flatten_operators(node, op_pair.main, op_pair.inverse)

    table.sort(flattened, utils.less_node)

    for _,node in pairs(flattened) do
        node.node = self:visit(node.node)
    end

    local rebuilt = rebuild_tree(flattened, op_pair)

    return rebuild_single(rebuilt, op_pair)
end

return visitor
