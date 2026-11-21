
local utils = require('lib.compiler.utils')

local visitor = table.deep_copy(require('lib.compiler.visitor'))

local INT_MIN = -2147483648
local INT_MAX = 2147483647

--- @type table<CompilerBinaryOperator, CompilerBinaryOperator>
local swap = {
    ['=='] = '==',
    ['!='] = '!=',
    ['<'] = '>',
    ['>'] = '<',
    ['<='] = '>=',
    ['>='] = '<=',
}

local wildcard_signals = {
    ['signal-each'] = true,
    ['signal-anything'] = true,
    ['signal-everything'] = true,
}

local wire_intrinsics = {red = true, green = true, input = true}

--- @param node CompilerAstNode
--- @param plain boolean? only accept nodes a decider can read directly (no `~`)
--- @return boolean
local function is_signal_like(node, plain)
    if node.kind == 'signal' then
        return not (node.signal.type == 'virtual' and wildcard_signals[node.signal.name])
    elseif node.kind == 'intrinsic' and wire_intrinsics[node.name] then
        return is_signal_like(node.arguments[1], plain)
    elseif node.kind == 'unary' and node.op == '~' then
        return not plain and is_signal_like(node.operand, plain)
    end
    return false
end

--- @param original CompilerAstNodeBinary
--- @param op CompilerBinaryOperator
--- @param left CompilerAstNode
--- @param right CompilerAstNode
--- @return CompilerAstNodeBinary
local function make_comparison(original, op, left, right)
    --- @type CompilerAstNodeBinary
    return {
        kind = 'binary',
        type = 'boolean',
        op = op,
        left = left,
        right = right,
        pos = original.pos,
    }
end

--- @type table<CompilerBinaryOperator, fun(a: integer, b: integer): boolean>
local compare = {
    ['=='] = function(a, b) return a == b end,
    ['!='] = function(a, b) return a ~= b end,
    ['<'] = function(a, b) return a < b end,
    ['>'] = function(a, b) return a > b end,
    ['<='] = function(a, b) return a <= b end,
    ['>='] = function(a, b) return a >= b end,
}

--- @class CompilerLinearForm
--- @field const number
--- @field terms {coef: number, node: CompilerAstNode}[]
--- @field ok boolean

local LIMIT = 2 ^ 40

--- @param state CompilerLinearForm
--- @param node CompilerAstNode
--- @param coef number
local function add_atom(state, node, coef)
    for _, term in ipairs(state.terms) do
        if utils.compare_ast(term.node, node) then
            term.coef = term.coef + coef
            return
        end
    end
    table.insert(state.terms, {coef = coef, node = node})
end

--- @param node CompilerAstNode
--- @param mult number
--- @param state CompilerLinearForm
local function linear(node, mult, state)
    if math.abs(mult) > LIMIT or math.abs(state.const) > LIMIT then
        state.ok = false
        return
    end

    local kind = node.kind
    if kind == 'integer' then
        state.const = state.const + mult * node.value
    elseif kind == 'unary' and node.op == '-' then
        linear(node.operand, -mult, state)
    elseif kind == 'unary' and node.op == '+' then
        linear(node.operand, mult, state)
    elseif kind == 'binary' and node.op == '+' then
        linear(node.left, mult, state)
        linear(node.right, mult, state)
    elseif kind == 'binary' and node.op == '-' then
        linear(node.left, mult, state)
        linear(node.right, -mult, state)
    elseif kind == 'binary' and node.op == '*' and node.left.kind == 'integer' then
        linear(node.right, mult * node.left.value, state)
    elseif kind == 'binary' and node.op == '*' and node.right.kind == 'integer' then
        linear(node.left, mult * node.right.value, state)
    elseif kind == 'intrinsic' and node.type == 'number' and node.name == 'sum' then
        for _, arg in ipairs(node.arguments) do
            linear(arg, mult, state)
        end
    elseif kind == 'intrinsic' and node.type == 'number' and node.name == 'prod' then
        local factor = 1
        --- @type CompilerAstNode[]
        local others = {}
        for _, arg in ipairs(node.arguments) do
            if arg.kind == 'integer' then
                factor = factor * arg.value
            else
                table.insert(others, arg)
            end
        end
        if #others == 0 then
            state.const = state.const + mult * factor
        elseif #others == 1 then
            linear(others[1], mult * factor, state)
        else
            add_atom(state, node, mult)
        end
    else
        add_atom(state, node, mult)
    end
end

--- @param op CompilerBinaryOperator
--- @param k number
--- @return boolean
local function out_of_range_result(op, k)
    if k > INT_MAX then
        return op == '<' or op == '<=' or op == '!='
    else
        return op == '>' or op == '>=' or op == '!='
    end
end

--- @param a number
--- @param op CompilerBinaryOperator
--- @param k number
--- @return CompilerBinaryOperator?, number|boolean
local function solve(a, op, k)
    if a < 0 then
        a, k, op = -a, -k, swap[op]
    end

    if op == '==' or op == '!=' then
        if k % a ~= 0 then
            return nil, (op == '!=')
        end
        return op, k / a
    elseif op == '>' then
        return '>', math.floor(k / a)
    elseif op == '>=' then
        return '>=', math.ceil(k / a)
    elseif op == '<' then
        return '<', math.ceil(k / a)
    else
        return '<=', math.floor(k / a)
    end
end

--- @param node CompilerAstNodeBinary
--- @return CompilerAstNode
local isolate

--- @param node CompilerAstNodeBinary
--- @return CompilerAstNode
isolate = function(node)
    local op = node.op
    local left = node.left
    local right = node.right

    if left.kind == 'unary' and left.op == '~' and right.kind == 'integer' then
        return make_comparison(node, swap[op], left.operand, utils.make_integer(utils.int32.bnot(right.value), right.pos))
    elseif right.kind == 'unary' and right.op == '~' and left.kind == 'integer' then
        return make_comparison(node, op, right.operand, utils.make_integer(utils.int32.bnot(left.value), left.pos))
    end

    if is_signal_like(left, true) and (right.kind == 'integer' or is_signal_like(right, true)) then
        return node
    end

    --- @type CompilerLinearForm
    local state = {const = 0, terms = {}, ok = true}
    linear(left, 1, state)
    linear(right, -1, state)
    if not state.ok or math.abs(state.const) > LIMIT then
        return node
    end
    for _, term in ipairs(state.terms) do
        if math.abs(term.coef) > LIMIT then
            return node
        end
    end

    --- @type {coef: number, node: CompilerAstNode}[]
    local terms = {}
    for _, term in ipairs(state.terms) do
        if term.coef ~= 0 then
            table.insert(terms, term)
        end
    end
    local const = state.const

    if #terms == 0 then
        return utils.make_boolean(compare[op](const, 0), node.pos)
    elseif #terms == 1 and is_signal_like(terms[1].node) then
        local new_op, k = solve(terms[1].coef, op, -const)
        if not new_op then
            return utils.make_boolean(k --[[@as boolean]], node.pos)
        end
        k = (k --[[@as number]]) + 0
        if k > INT_MAX or k < INT_MIN then
            return utils.make_boolean(out_of_range_result(new_op, k), node.pos)
        end
        local result = make_comparison(node, new_op, terms[1].node, utils.make_integer(k, node.pos))
        if terms[1].node.kind == 'unary' then
            return isolate(result)
        end
        return result
    elseif #terms == 2 and const == 0 and is_signal_like(terms[1].node) and is_signal_like(terms[2].node) then
        local a, b = terms[1], terms[2]
        if a.coef == 1 and b.coef == -1 then
            return make_comparison(node, op, a.node, b.node)
        elseif a.coef == -1 and b.coef == 1 then
            return make_comparison(node, op, b.node, a.node)
        end
    end

    return node
end

local default_visit_binary = visitor.visit_binary
function visitor.visit_binary(self, node) --[[@diagnostic disable-line]]
    node = default_visit_binary(self, node) --[[@as CompilerAstNodeBinary]]

    if compare[node.op] and node.left.type ~= 'boolean' and node.right.type ~= 'boolean' then
        return isolate(node)
    end

    return node
end

return visitor
