
local utils = require('lib.compiler.utils')
local default_visitor = require('lib.compiler.visitor')

local visitor = table.deep_copy(default_visitor)

--- @type table<CompilerBinaryOperator, CompilerBinaryOperator>
local swapped_comparisons = {
    ['=='] = '==',
    ['!='] = '!=',
    ['<'] = '>',
    ['>'] = '<',
    ['<='] = '>=',
    ['>='] = '<=',
}

--- @type table<CompilerIntrinsic, {op: CompilerBinaryOperator, identity: boolean}>
local boolean_expansion = {
    ['and'] = {op = '&&', identity = true},
    ['or'] = {op = '||', identity = false},
    ['xor'] = {op = '!=', identity = false},
}

--- @param node CompilerAstNode
local function simple_negate(node)
    if node.kind == 'boolean' then
        return utils.make_boolean(node.value, node.pos)
    end

    --- @type CompilerAstNodeUnary
    return {
        kind = 'unary',
        type = 'boolean',
        op = '!',
        operand = node,
        pos = node.pos,
    }
end

local default_visit_intrinsic = visitor.visit_intrinsic
function visitor.visit_intrinsic(self, node) --[[@diagnostic disable-line]]
    node = default_visit_intrinsic(self, node) --[[@as CompilerAstNodeIntrinsic]]

    if node.type ~= 'boolean' then
        return node
    end

    local expansion = boolean_expansion[node.name]
    if expansion then
        return self:visit(utils.expand_general_intrinsic(node, expansion))
    end

    return node
end

--- @param visitor CompilerAstVisitor
--- @param node CompilerAstNodeBinary
local function normalize_equals(visitor, node)
    local left = node.left
    local right = node.right

    if left.type ~= 'boolean' or right.type ~= 'boolean' then
        return node
    end

    --- @type CompilerAstNodeBinary
    local new_left = {
        kind = 'binary',
        type = 'boolean',
        op = '&&',
        left = left,
        right = right,
        pos = node.pos,
    }

    --- @type CompilerAstNodeBinary
    local new_right = {
        kind = 'binary',
        type = 'boolean',
        op = '&&',
        left = simple_negate(left),
        right = simple_negate(right),
        pos = node.pos,
    }

    --- @type CompilerAstNodeBinary
    node = {
        kind = 'binary',
        type = 'boolean',
        op = '||',
        left = new_left,
        right = new_right,
        pos = node.pos,
    }

    return visitor:visit(node)
end

--- @param visitor CompilerAstVisitor
--- @param node CompilerAstNodeBinary
local function normalize_not_equals(visitor, node)
    local left = node.left
    local right = node.right

    if left.type ~= 'boolean' or right.type ~= 'boolean' then
        return node
    end

    --- @type CompilerAstNodeBinary
    local new_left = {
        kind = 'binary',
        type = 'boolean',
        op = '&&',
        left = left,
        right = simple_negate(right),
        pos = node.pos,
    }

    --- @type CompilerAstNodeBinary
    local new_right = {
        kind = 'binary',
        type = 'boolean',
        op = '&&',
        left = simple_negate(left),
        right = right,
        pos = node.pos,
    }

    --- @type CompilerAstNodeBinary
    node = {
        kind = 'binary',
        type = 'boolean',
        op = '||',
        left = new_left,
        right = new_right,
        pos = node.pos,
    }

    return visitor:visit(node)
end

--- @param visitor CompilerAstVisitor
--- @param node CompilerAstNodeBinary
local function normalize_and(visitor, node)
    local left = node.left
    local right = node.right

    if left.kind == 'binary' and left.op == '||' then
        -- Ok
    elseif right.kind == 'binary' and right.op == '||' then
        local tmp = left
        left = right
        right = tmp
    else
        return node
    end

    --- @type CompilerAstNodeBinary
    local new_left = {
        kind = 'binary',
        type = 'boolean',
        op = '&&',
        left = left.left,
        right = right,
        pos = node.pos,
    }

    --- @type CompilerAstNodeBinary
    local new_right = {
        kind = 'binary',
        type = 'boolean',
        op = '&&',
        left = left.right,
        right = right,
        pos = node.pos,
    }

    --- @type CompilerAstNodeBinary
    node = {
        kind = 'binary',
        type = 'boolean',
        op = '||',
        left = new_left,
        right = new_right,
        pos = node.pos,
    }

    return visitor:visit(node)
end

--- @type table<CompilerBinaryOperator, fun(visitor: CompilerAstVisitor, node: CompilerAstNodeBinary): CompilerAstNode>
local binary_normalization = {
    ['=='] = normalize_equals,
    ['!='] = normalize_not_equals,
    ['&&'] = normalize_and,
}

local default_visit_binary = visitor.visit_binary
function visitor.visit_binary(self, node) --[[@diagnostic disable-line]]
    node = default_visit_binary(self, node) --[[@as CompilerAstNodeBinary]]

    if node.type ~= 'boolean' then
        return node
    end

    local swapped_op = swapped_comparisons[node.op]
    if swapped_op then
        local left = node.left
        local right = node.right

        if left.const and not right.const then
            node = utils.copy_node(node) --[[@as CompilerAstNodeBinary]]
            node.op = swapped_op
            node.left = right
            node.right = left
        end
    end

    local normalization = binary_normalization[node.op]
    if normalization then
        return normalization(self, node)
    end

    return node
end

local default_visit_conditional = visitor.visit_conditional
function visitor.visit_conditional(self, node) --[[@diagnostic disable-line]]
    node = default_visit_conditional(self, node) --[[@as CompilerAstNodeConditional]]

    if node.type ~= 'boolean' then
        return node
    end

    --- @type CompilerAstNodeBinary
    local left = {
        kind = 'binary',
        type = 'boolean',
        op = '&&',
        left = node.condition,
        right = node.then_branch,
        pos = node.pos,
    }

    --- @type CompilerAstNodeBinary
    local right = {
        kind = 'binary',
        type = 'boolean',
        op = '&&',
        left = simple_negate(node.condition),
        right = node.else_branch,
        pos = node.pos,
    }

    --- @type CompilerAstNodeBinary
    node = {
        kind = 'binary',
        type = 'boolean',
        op = '||',
        left = left,
        right = right,
        pos = node.pos,
    }

    return self:visit(node)
end

return visitor
