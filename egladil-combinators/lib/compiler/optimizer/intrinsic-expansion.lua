
local utils = require('lib.compiler.utils')
local default_visitor = require('lib.compiler.visitor')

local visitor = table.deep_copy(default_visitor)


--- @type table<CompilerIntrinsic, {op: CompilerBinaryOperator, identity: integer}>
local arithmetic_expansion = {
    ['sum'] = {op = '+', identity = 0},
    ['prod'] = {op = '*', identity = 1},
    ['and'] = {op = '&', identity = -1},
    ['or'] = {op = '|', identity = 0},
    ['xor'] = {op = '^', identity = 0},
}

--- @type table<CompilerIntrinsic, {op: CompilerBinaryOperator, identity: boolean}>
local boolean_expansion = {
    ['and'] = {op = '&&', identity = true},
    ['or'] = {op = '||', identity = false},
    ['xor'] = {op = '!=', identity = false},
}

local default_visit_intrinsic = visitor.visit_intrinsic
function visitor.visit_intrinsic(self, node) --[[@diagnostic disable-line]]
    node = default_visit_intrinsic(self, node) --[[@as CompilerAstNodeIntrinsic]]

    if node.type == 'number' then
        local expansion = arithmetic_expansion[node.name]
        if expansion then
            return utils.expand_general_intrinsic(node, expansion)
        end
    elseif node.type == 'boolean' then
        local expansion = boolean_expansion[node.name]
        if expansion then
            return utils.expand_general_intrinsic(node, expansion)
        end
    end
    return node
end

return visitor
