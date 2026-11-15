
local utils = require('lib.compiler.utils')
local visitor = table.deep_copy(require('lib.compiler.visitor'))

--- @type table<CompilerBinaryOperator, {main: CompilerBinaryOperator, inverse: CompilerBinaryOperator?, identity: integer|boolean, intrinsic: CompilerIntrinsic}>
local operator_pairs = {
    ['+'] = {main = '+', inverse = '-', identity = 0, intrinsic = 'sum'},
    ['-'] = {main = '+', inverse = '-', identity = 0, intrinsic = 'sum'},
    ['*'] = {main = '*', identity = 1, intrinsic = 'prod'},
    ['&'] = {main = '&', identity = -1, intrinsic = 'and'},
    ['|'] = {main = '|', identity = 0, intrinsic = 'or'},
    ['^'] = {main = '^', identity = 0, intrinsic = 'xor'},
    ['&&'] = {main = '&&', identity = true, intrinsic = 'and'},
    ['||'] = {main = '||', identity = false, intrinsic = 'or'},
    ['!='] = {main = '!=', identity = false, intrinsic = 'xor'},
}

--- @param node CompilerNodeWithOperator
--- @param op_pair {main: CompilerBinaryOperator, inverse: CompilerBinaryOperator?, identity: integer|boolean, intrinsic: CompilerIntrinsic}
local function normalize_node(node, op_pair)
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
            left = utils.make_integer(op_pair.identity, node.node.pos), --[[@diagnostic disable-line]]
            right = node.node,
            pos = node.node.pos,
        }
    end
end

--- @param visitor CompilerAstVisitor
--- @param node CompilerAstNodeUnary|CompilerAstNodeBinary
--- @param op_pair {main: CompilerBinaryOperator, inverse: CompilerBinaryOperator?, identity: integer|boolean, intrinsic: CompilerIntrinsic}
local function flatten_to_intrinsic(visitor, node, op_pair)
    local flattened = utils.flatten_operators(node, op_pair.main, op_pair.inverse)

    --- @type CompilerAstNode[]
    local args = {}
    for _,node in pairs(flattened) do
        node.node = visitor:visit(node.node)
        table.insert(args, normalize_node(node, op_pair))
    end

    --- @type CompilerAstNodeIntrinsic
    return {
        kind = 'intrinsic',
        type = node.type,
        name = op_pair.intrinsic,
        arguments = args,
        pos = node.pos,
    }
end

local default_visit_binary = visitor.visit_binary
function visitor.visit_binary(self, node) --[[@diagnostic disable-line]]
    local op_pair = operator_pairs[node.op]
    if not op_pair or not op_pair.intrinsic then
        node = default_visit_binary(self, node) --[[@as CompilerAstNodeBinary]]
        return node
    end

    if node.type ~= type(op_pair.identity) then
        node = default_visit_binary(self, node) --[[@as CompilerAstNodeBinary]]
        return node
    end

    return flatten_to_intrinsic(self, node, op_pair)
end

return visitor
