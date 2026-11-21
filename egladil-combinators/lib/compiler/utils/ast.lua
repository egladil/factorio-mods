local default_visitor = require('lib.compiler.visitor')
local hash = require('__egladil-lib__/lib/hash.lua')

local utils = {}

--- @param pos CompilerSimplePosition
--- @param other CompilerSimplePosition
function utils.inclusive_simple_pos(pos, other)
    --- @type CompilerSimplePosition
    return {
        start = math.min(pos.start, other.start),
        finish = math.max(pos.finish, other.finish),
    }
end

--- @param pos CompilerPosition
--- @param other CompilerPosition
function utils.inclusive_pos(pos, other)
    --- @type CompilerPosition
    return {
        main = table.shallow_copy(pos.main),
        inclusive = utils.inclusive_simple_pos(pos.inclusive, other.inclusive),
        extended = utils.inclusive_simple_pos(pos.extended, other.extended),
    }
end

--- @generic T
--- @param node T
--- @return T
function utils.copy_node(node)
    node = table.shallow_copy(node)
    node.pos = table.deep_copy(node.pos)
    return node
end

--- @param value integer
--- @param pos CompilerPosition
function utils.make_integer(value, pos)
    --- @type CompilerAstNodeInteger
    return {
        kind = 'integer',
        type = 'number',
        const = true,
        value = value,
        pos = pos,
    }
end

--- @param value boolean
--- @param pos CompilerPosition
function utils.make_boolean(value, pos)
    --- @type CompilerAstNodeBoolean
    return {
        kind = 'boolean',
        type = 'boolean',
        const = true,
        value = value,
        pos = pos,
    }
end

--- @param value boolean|integer
--- @param pos CompilerPosition
function utils.make_constant(value, pos)
    local type = type(value)
    if type == 'number' then
        return utils.make_integer(value, pos)
    elseif type == 'boolean' then
        return utils.make_boolean(value, pos)
    else
        assert(false)
    end
end



--- @param lhs CompilerAstNode
--- @param rhs CompilerAstNode
function utils.compare_ast(lhs, rhs)
    if lhs == rhs then
        return true
    end

    for k, v_lhs in pairs(lhs) do
        local v_rhs = rhs[k]

        if k == 'pos' then
            -- Ignore
        elseif type(v_lhs) == 'table' and type(v_rhs) == 'table' then
            if not utils.compare_ast(v_lhs, rhs[k]) then
                return false
            end
        elseif v_lhs ~= v_rhs then
            return false
        end
    end

    for k,_ in pairs(rhs) do
        if k ~= 'pos' and lhs[k] == nil then
            return false
        end
    end

    return true
end

--- @type table<CompilerNodeKind, integer>
local kind_sort_order = {
    ['integer'] = 10,
    ['boolean'] = 9,
    ['signal'] = 8,
    ['identifier'] = -1,
    ['tag'] = -2,
    ['call'] = 2,
    ['intrinsic'] = 3,
    ['unary'] = 7,
    ['binary'] = 6,
    ['conditional'] = 5,
}

--- @param lhs CompilerAstNode
--- @param rhs CompilerAstNode
function utils.less_node(lhs, rhs)
    if lhs == rhs then
        return false
    end

    if lhs.const ~= rhs.const then
        return (lhs.const and 1 or 0) < (rhs.const and 1 or 0)
    end

    if lhs.type ~= rhs.type then
        return (lhs.type or '') < (rhs.type or '')
    end

    if lhs.kind ~= rhs.kind then
        return (kind_sort_order[lhs.kind] or 0) < (kind_sort_order[rhs.kind] or 0)
    end

    return false
end

local integer_hash = hash.fnv1a('integer')
local boolean_hash = hash.fnv1a('boolean')
local ref_hash = hash.fnv1a('ref')

--- @param ast CompilerAstNode
--- @param cache table<CompilerAstNode, integer>?
--- @return integer
function utils.hash_ast(ast, cache)
    cache = cache or {}

    local visitor = table.deep_copy(default_visitor)

    --- @param node CompilerAstNode
    --- @return integer
    local function sub_hash(node)
        if not cache[node] then
            visitor:visit(node)
        end
        return cache[node]
    end

    function visitor.visit_integer(self, node) --[[@diagnostic disable-line]]
        cache[node] = hash.fnv1a{integer_hash, node.value}
        return node
    end

    function visitor.visit_boolean(self, node) --[[@diagnostic disable-line]]
        cache[node] = hash.fnv1a{boolean_hash, node.value and 1 or 0}
        return node
    end

    function visitor.visit_identifier(self, node) --[[@diagnostic disable-line]]
        cache[node] = hash.fnv1a(node.name)
        return node
    end

    function visitor.visit_signal(self, node) --[[@diagnostic disable-line]]
        local type = hash.fnv1a(node.signal.type or 0)
        local name = hash.fnv1a(node.signal.name or 0)
        local quality = hash.fnv1a(node.signal.quality or 0)
        cache[node] = hash.fnv1a{type, name, quality}
        return node
    end

    function visitor.visit_tag(self, node) --[[@diagnostic disable-line]]
        local name = hash.fnv1a(node.name or 0)
        local value = hash.fnv1a(node.value or 0)
        local quality = hash.fnv1a(node.quality or 0)
        cache[node] = hash.fnv1a{name, value, quality}
        return node
    end

    function visitor.visit_call(self, node) --[[@diagnostic disable-line]]
        local parts = {hash.fnv1a(node.name)}
        for _, arg in ipairs(node.arguments) do
            table.insert(parts, sub_hash(arg))
        end
        cache[node] = hash.fnv1a(parts)
        return node
    end

    function visitor.visit_intrinsic(self, node) --[[@diagnostic disable-line]]
        local parts = {hash.fnv1a(node.name)}
        for _, arg in ipairs(node.arguments) do
            table.insert(parts, sub_hash(arg))
        end
        cache[node] = hash.fnv1a(parts)
        return node
    end

    function visitor.visit_unary(self, node) --[[@diagnostic disable-line]]
        local op = hash.fnv1a(node.op)
        cache[node] = hash.fnv1a{op, sub_hash(node.operand)}
        return node
    end

    function visitor.visit_binary(self, node) --[[@diagnostic disable-line]]
        local op = hash.fnv1a(node.op)
        cache[node] = hash.fnv1a{op, sub_hash(node.left), sub_hash(node.right)}
        return node
    end

    function visitor.visit_conditional(self, node) --[[@diagnostic disable-line]]
        self:visit(node.condition)
        self:visit(node.then_branch)
        self:visit(node.else_branch)
        cache[node] = hash.fnv1a{sub_hash(node.condition), sub_hash(node.then_branch), sub_hash(node.else_branch)}
        return node
    end

    return sub_hash(ast)
end

return utils
