
local utils = require('lib.compiler.utils')
local default_visitor = require('lib.compiler.visitor')

--- @alias CompilerNegationRule {new_op: CompilerBinaryOperator, negate: ('both'|'left')?, only_if_cancels: boolean?, comparison: boolean?}

--- @type table<CompilerBinaryOperator, CompilerNegationRule>
local arithmetic_negations = {
    ['+'] = {new_op = '-', negate = 'left'},
    ['-'] = {new_op = '+', negate = 'left'},
    ['*'] = {new_op = '*', negate = 'left'},
}

--- @type table<CompilerBinaryOperator, CompilerNegationRule>
local bitwise_negations = {
    ['&'] = {new_op = '|', negate = 'both', only_if_cancels = true},
    ['|'] = {new_op = '&', negate = 'both', only_if_cancels = true},
    ['^'] = {new_op = '^', negate = 'left'},
}

--- @type table<CompilerBinaryOperator, CompilerNegationRule>
local boolean_negations = {
    ['=='] = {new_op = '!=', comparison = true},
    ['!='] = {new_op = '==', comparison = true},
    ['<'] = {new_op = '>=', comparison = true},
    ['>'] = {new_op = '<=', comparison = true},
    ['<='] = {new_op = '>', comparison = true},
    ['>='] = {new_op = '<', comparison = true},
    ['&&'] = {new_op = '||', negate = 'both'},
    ['||'] = {new_op = '&&', negate = 'both'},
}

--- @type table<string, string>
local wildcard_swap = {
    ['signal-everything'] = 'signal-anything',
    ['signal-anything'] = 'signal-everything',
}

local wire_intrinsics = {red = true, green = true, input = true}

--- @param node CompilerAstNode
--- @return CompilerAstNode
local function swap_wildcard(node)
    if node.kind == 'signal' then
        local swapped = node.signal.type == 'virtual' and wildcard_swap[node.signal.name]
        if swapped then
            node = utils.copy_node(node) --[[@as CompilerAstNodeSignal]]
            node.signal = table.shallow_copy(node.signal)
            node.signal.name = swapped
        end
    elseif node.kind == 'intrinsic' and wire_intrinsics[node.name] then
        local argument = swap_wildcard(node.arguments[1])
        if argument ~= node.arguments[1] then
            node = utils.copy_node(node) --[[@as CompilerAstNodeIntrinsic]]
            node.arguments = {argument}
        end
    end
    return node
end

--- @param node CompilerAstNodeBinary
--- @return CompilerAstNodeBinary
local function negate_comparison(node)
    local rule = boolean_negations[node.op]
    assert(rule and rule.comparison)
    node = utils.copy_node(node) --[[@as CompilerAstNodeBinary]]
    node.op = rule.new_op
    node.left = swap_wildcard(node.left)
    node.right = swap_wildcard(node.right)
    return node
end

--- @param ast CompilerAstNodeUnary
--- @param node CompilerAstNode
local function cancels(ast, node)
    return node.kind == 'integer' or node.kind == 'boolean' or (node.kind == 'unary' and node.op == ast.op)
end

local binary_negation_sets = {
    ['-'] = arithmetic_negations,
    ['~'] = bitwise_negations,
    ['!'] = boolean_negations,
}

--- @param ast CompilerAstNodeUnary
local function reduce_plus(ast)
    return ast.operand
end

--- @param ast CompilerAstNodeUnary
local function reduce_negation(ast)
    local binary_negation_set = binary_negation_sets[ast.op]
    if not binary_negation_set then
        return ast
    end

    local visitor = table.deep_copy(default_visitor)

    --- @param node CompilerAstNode
    local function negate(node)
        local new_node = utils.copy_node(ast) --[[@as CompilerAstNodeUnary]]
        new_node.operand = node
        return new_node
    end

    function visitor.visit_integer(self, node) --[[@diagnostic disable-line]]
        return ast
    end

    function visitor.visit_boolean(self, node) --[[@diagnostic disable-line]]
        return ast
    end

    function visitor.visit_identifier(self, node) --[[@diagnostic disable-line]]
        return ast
    end

    function visitor.visit_signal(self, node) --[[@diagnostic disable-line]]
        return ast
    end

    function visitor.visit_tag(self, node) --[[@diagnostic disable-line]]
        return ast
    end

    function visitor.visit_call(self, node) --[[@diagnostic disable-line]]
        return ast
    end

    function visitor.visit_intrinsic(self, node) --[[@diagnostic disable-line]]
        return ast
    end

    function visitor.visit_unary(self, node) --[[@diagnostic disable-line]]
        if node.type ~= ast.type then
            return ast
        end

        if node.op ~= ast.op then
            return ast
        end

        return node.operand
    end

    function visitor.visit_binary(self, node) --[[@diagnostic disable-line]]
        if node.type ~= ast.type then
            return ast
        end

        local negation = binary_negation_set[node.op]
        if not negation then
            return ast
        end

        if negation.only_if_cancels and not (cancels(ast, node.left) or cancels(ast, node.right)) then
            return ast
        end

        if negation.comparison then
            return negate_comparison(node)
        end

        node = utils.copy_node(node) --[[@as CompilerAstNodeBinary]]
        node.op = negation.new_op

        if negation.negate == 'both' then
            node.left = negate(node.left)
            node.right = negate(node.right)
        elseif negation.negate == 'left' then
            node.left = negate(node.left)
        end

        return node
    end

    function visitor.visit_conditional(self, node) --[[@diagnostic disable-line]]
        if not (cancels(ast, node.then_branch) and cancels(ast, node.else_branch)) then
            return ast
        end
        node = utils.copy_node(node) --[[@as CompilerAstNodeConditional]]
        node.then_branch = negate(node.then_branch)
        node.else_branch = negate(node.else_branch)
        return node
    end

    return visitor:visit(ast.operand)
end

--- @type table<CompilerUnaryOperator, fun(ast: CompilerAstNodeUnary): CompilerAstNode>
local unary_reductions = {
    ['+'] = reduce_plus,
    ['-'] = reduce_negation,
    ['!'] = reduce_negation,
    ['~'] = reduce_negation,
}

local visitor = table.deep_copy(default_visitor)

local default_visit_unary = visitor.visit_unary
function visitor.visit_unary(self, node) --[[@diagnostic disable-line]]
    local reduction = unary_reductions[node.op]
    if not reduction then
        return default_visit_unary(self, node)
    end

    local new_node = reduction(node)
    if new_node == node then
        return default_visit_unary(self, node)
    end

    return self:visit(new_node)
end

--- @type table<CompilerBinaryOperator, table<CompilerUnaryOperator, true>>
local binary_reductions = {
    ['<'] = {['-'] = true, ['~'] = true},
    ['>'] = {['-'] = true, ['~'] = true},
    ['<='] = {['-'] = true, ['~'] = true},
    ['>='] = {['-'] = true, ['~'] = true},
    ['=='] = {['-'] = true, ['~'] = true},
    ['!='] = {['-'] = true, ['~'] = true},
}

local default_visit_binary = visitor.visit_binary
function visitor.visit_binary(self, node) --[[@diagnostic disable-line]]
    local reduction = binary_reductions[node.op]
    if not reduction then
        return default_visit_binary(self, node)
    end

    local left = node.left
    local right = node.right

    if left.kind ~= 'unary' or right.kind ~= 'unary' then
        return default_visit_binary(self, node)
    end

    if left.op ~= right.op or not reduction[left.op] or not reduction[right.op] then
        return default_visit_binary(self, node)
    end

    node = utils.copy_node(node)
    node.left = right.operand
    node.right = left.operand

    return default_visit_binary(self, node)
end

visitor.negate_comparison = negate_comparison

return visitor
