
local default_visitor = require('lib.compiler.visitor')
local hash = require('__egladil-lib__/lib/hash.lua')

local utils = {}

--- @type table<CompilerBinaryOperator, ArithmeticCombinatorParameterOperation>
utils.arithmetic_combinator_op = {
    ['*'] = '*',
    ['/'] = '/',
    ['+'] = '+',
    ['-'] = '-',
    ['%'] = '%',
    ['<<'] = '<<',
    ['>>'] = '>>',
    ['&'] = 'AND',
    ['|'] = 'OR',
    ['^'] = 'XOR',
}

--- @type table<CompilerBinaryOperator, ComparatorString>
utils.decider_combinator_op = {
    ['=='] = '=',
    ['>'] = '>',
    ['<'] = '<',
    ['>='] = '≥',
    ['<='] = '≤',
    ['!='] = '≠',
}

--- @type table<ArithmeticCombinatorParameterOperation|ComparatorString, CompilerBinaryOperator>
utils.ast_binary_op = table.deep_merge({
    table.inverted(utils.arithmetic_combinator_op),
    table.inverted(utils.decider_combinator_op),
    {
        ['>='] = '>=',
        ['<='] = '<=',
        ['!='] = '!=',
    },
})

--- @type table<string, CompilerUnaryOperator>
utils.unary_ops = {
    ['+'] = '+',
    ['-'] = '-',
    ['~'] = '~',
    ['!'] = '!',
}

--- @type table<string, CompilerBinaryOperator>
utils.binary_ops = {
    ['&&'] = '&&',
    ['||'] = '||',
    ['&'] = '&',
    ['|'] = '|',
    ['^'] = '^',
    ['<<'] = '<<',
    ['>>'] = '>>',
    ['=='] = '==',
    ['!='] = '!=',
    ['<'] = '<',
    ['>'] = '>',
    ['<='] = '<=',
    ['>='] = '>=',
    ['+'] = '+',
    ['-'] = '-',
    ['*'] = '*',
    ['/'] = '/',
}

--- @type {type: SignalIDType, key: string, tag: string?}[]
utils.signal_search_order = {
    {type = 'item', key = 'item', tag = 'item'},
    {type = 'fluid', key = 'fluid', tag = 'fluid'},
    {type = 'virtual', key = 'virtual_signal', tag = 'virtual-signal'},
    {type = 'entity', key = 'entity', tag = 'entity'},
    {type = 'recipe', key = 'recipe', tag = 'recipe'},
    {type = 'space-location', key = 'space_location', tag = 'space-location'},
    {type = 'space-location', key = 'space_location', tag = 'planet'},
    {type = 'asteroid-chunk', key = 'asteroid_chunk'},
    {type = 'quality', key = 'quality', tag = 'quality'},
}

--- @type table<SignalIDType, {type: SignalIDType, key: string, tag: string?}>
utils.signal_to_entry = {}
--- @type table<string, {type: SignalIDType, key: string, tag: string?}>
utils.tag_to_signal_entry = {}
for _, entry in pairs(utils.signal_search_order) do
    utils.signal_to_entry[entry.type] = entry
    if entry.tag then
        utils.tag_to_signal_entry[entry.tag] = entry
    end
end

--- @param v number
--- @return integer
function utils.to_int32(v)
    v = v % 4294967296
    if v >= 2147483648 then
        v = v - 4294967296
    end
    return v
end

local to_int32 = utils.to_int32

utils.int32 = {}

--- @param a integer
--- @param b integer
function utils.int32.add(a, b) return to_int32(a + b) end
--- @param a integer
--- @param b integer
function utils.int32.sub(a, b) return to_int32(a - b) end
--- @param a integer
--- @param b integer
function utils.int32.mul(a, b)
    local b_low = b % 65536
    local b_high = (b - b_low) / 65536
    return to_int32(to_int32(a * b_high) * 65536 + a * b_low)
end
--- @param a integer
function utils.int32.neg(a) return to_int32(-a) end
--- @param a integer
function utils.int32.bnot(a) return to_int32(bit32.bnot(a)) end
--- @param a integer
--- @param b integer
function utils.int32.band(a, b) return to_int32(bit32.band(a, b)) end
--- @param a integer
--- @param b integer
function utils.int32.bor(a, b) return to_int32(bit32.bor(a, b)) end
--- @param a integer
--- @param b integer
function utils.int32.bxor(a, b) return to_int32(bit32.bxor(a, b)) end

--- @param a integer
--- @param b integer
function utils.int32.div(a, b)
    if b == 0 then
        return 0
    end
    local q = a / b
    q = (q >= 0) and math.floor(q) or math.ceil(q)
    if q > 2147483647 then
        return 0
    end
    return q
end

--- @param a integer
--- @param b integer
function utils.int32.mod(a, b)
    if b == 0 then
        return 0
    end
    return to_int32(math.fmod(a, b))
end

--- @param a integer
--- @param n integer
function utils.int32.shl(a, n)
    return to_int32(bit32.lshift(a, n % 32))
end

--- @param a integer
--- @param n integer
function utils.int32.shr(a, n)
    return to_int32(bit32.arshift(a, n % 32))
end

--- @param a integer
--- @param b integer
function utils.int32.pow(a, b)
    if b < 0 then
        if a == 1 then
            return 1
        elseif a == -1 then
            return (b % 2 == 0) and 1 or -1
        end
        return 0
    end
    local result = 1
    local base = a
    while b > 0 do
        if b % 2 == 1 then
            result = utils.int32.mul(result, base)
        end
        base = utils.int32.mul(base, base)
        b = math.floor(b / 2)
    end
    return result
end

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

--- @param s string
function utils.strip_formatting_tags(s)
    return (s:gsub('%[/?color[^%]]*%]', '')
             :gsub('%[/?font[^%]]*%]', ''))
end

--- @param pos CompilerSimplePosition|integer
local function extract_pos(pos)
    if type(pos) == 'number' then
        return pos, pos+1
    else
        return pos.start, pos.finish
    end
end

--- @param s string
--- @param pos CompilerSimplePosition|integer
--- @param start_tag string
--- @param end_tag string
local function add_tags(s, pos, start_tag, end_tag)
    local start, finish = extract_pos(pos)
    return s:sub(1, start - 1) .. start_tag .. s:sub(start, finish - 1) .. end_tag .. s:sub(finish)
end

--- @param font string
--- @param color string
local function start_font_color(font, color)
    return ('[font=%s][color=%s]'):format(font, color)
end

local function end_font_color()
    return '[/color][/font]'
end

--- @param s string
--- @param pos CompilerSimplePosition|integer
function utils.add_error_formatting(s, pos)
    local start_default = start_font_color('egladil-jetbrains-mono-regular', '#6f6f6f')
    local end_default = end_font_color()
    local start_tag = end_default .. start_font_color('egladil-jetbrains-mono-italic', '#bf3f3f')
    local end_tag = end_font_color() .. start_default
    local start, finish = extract_pos(pos)
    if start >= #s then
        start_tag = start_tag .. '_'
    end
    return start_default .. add_tags(s, pos, start_tag, end_tag) .. end_default
end

local colors = {
    integer = '#b5cea8',
    constant = '#4FC1FF',
    identifier = '#9CDCFE',
    intrinsic = {
        red = 'red',
        green = 'green',
        input = 'orange',
        output = 'yellow',
    },
    call = '#DCDCAA',
    operator = '#C586C0',
}

--- @param s string
--- @param ast CompilerAstNode
function utils.syntax_highlight(s, ast)
    --- @type {pos: integer, prio: integer, tag: string}[]
    local tags = {}

    local visitor = table.deep_copy(default_visitor)

    --- @param color string
    --- @param pos CompilerSimplePosition
    function add_color(color, pos)
        table.insert(tags, {
            pos = pos.start,
            prio = 1,
            tag = ('[color=%s]'):format(color),
        })
        table.insert(tags, {
            pos = pos.finish,
            prio = 2,
            tag = '[/color]',
        })
    end

    function visitor.visit_integer(self, node) --[[@diagnostic disable-line]]
        add_color(colors.integer, node.pos.main)
        return node
    end

    function visitor.visit_boolean(self, node) --[[@diagnostic disable-line]]
        add_color(colors.constant, node.pos.main)
        return node
    end

    function visitor.visit_identifier(self, node) --[[@diagnostic disable-line]]
        add_color(colors.identifier, node.pos.main)
        return node
    end

    function visitor.visit_signal(self, node) --[[@diagnostic disable-line]]
        return node
    end

    function visitor.visit_tag(self, node) --[[@diagnostic disable-line]]
        return node
    end

    local default_visit_call = visitor.visit_call
    function visitor.visit_call(self, node) --[[@diagnostic disable-line]]
        node = default_visit_call(self, node) --[[@as CompilerAstNodeCall]]
        add_color(colors.call, node.pos.main)
        return node
    end

    local default_visit_intrinsic = visitor.visit_intrinsic
    function visitor.visit_intrinsic(self, node) --[[@diagnostic disable-line]]
        node = default_visit_intrinsic(self, node) --[[@as CompilerAstNodeIntrinsic]]
        local color = colors.intrinsic[node.name] or colors.call
        add_color(color, node.pos.main)
        return node
    end

    local default_visit_unary = visitor.visit_unary
    function visitor.visit_unary(self, node) --[[@diagnostic disable-line]]
        node = default_visit_unary(self, node) --[[@as CompilerAstNodeUnary]]
        add_color(colors.operator, node.pos.main)
        return node
    end

    local default_visit_binary = visitor.visit_binary
    function visitor.visit_binary(self, node) --[[@diagnostic disable-line]]
        node = default_visit_binary(self, node) --[[@as CompilerAstNodeBinary]]
        add_color(colors.operator, node.pos.main)
        return node
    end

    local default_visit_conditional = visitor.visit_conditional
    function visitor.visit_conditional(self, node) --[[@diagnostic disable-line]]
        node = default_visit_conditional(self, node) --[[@as CompilerAstNodeConditional]]
        add_color(colors.operator, node.pos.main)
        return node
    end

    visitor:visit(ast)

    table.sort(tags, function(a, b)
        if a.pos ~= b.pos then
            return a.pos > b.pos
        end
        return a.prio < b.prio
    end)

    for _,tag in pairs(tags) do
        s = s:sub(1, tag.pos - 1) .. tag.tag .. s:sub(tag.pos)
    end

    s = '[font=egladil-jetbrains-mono-regular]' .. s .. '[/font]'

    return s
end

--- @param ast CompilerAstNode
function utils.print_ast(ast)
    local s = ''

    local visitor = table.deep_copy(default_visitor)

    function visitor.visit_integer(self, node) --[[@diagnostic disable-line]]
        s = s .. node.value
        return node
    end

    function visitor.visit_boolean(self, node) --[[@diagnostic disable-line]]
        s = s .. (node.value and 'true' or 'false')
        return node
    end

    function visitor.visit_identifier(self, node) --[[@diagnostic disable-line]]
        s = s .. node.name
        return node
    end

    function visitor.visit_signal(self, node) --[[@diagnostic disable-line]]
        local entry = utils.signal_to_entry[node.signal.type]
        local tag = entry and entry.tag or 'item'
        if node.signal.quality then
            s = s .. ('[%s=%s,quality=%s]'):format(tag, node.signal.name, node.signal.quality)
        else
            s = s .. ('[%s=%s]'):format(tag, node.signal.name)
        end
        return node
    end

    function visitor.visit_tag(self, node) --[[@diagnostic disable-line]]
        if node.quality then
            s = s .. ('[%s=%s,quality=%s]'):format(node.name, node.value, node.quality)
        elseif node.value then
            s = s .. ('[%s=%s]'):format(node.name, node.value)
        else
            s = s .. ('[%s]'):format(node.name)
        end
        return node
    end

    function visitor.visit_call(self, node) --[[@diagnostic disable-line]]
        s = s .. node.name .. '('
        for i, arg in ipairs(node.arguments) do
            if i > 1 then
                s = s .. ', '
            end
            self:visit(arg)
        end
        s = s .. ')'
        return node
    end

    function visitor.visit_intrinsic(self, node) --[[@diagnostic disable-line]]
        s = s .. node.name .. '('
        for i, arg in ipairs(node.arguments) do
            if i > 1 then
                s = s .. ', '
            end
            self:visit(arg)
        end
        s = s .. ')'
        return node
    end

    function visitor.visit_unary(self, node) --[[@diagnostic disable-line]]
        s = s .. node.op
        self:visit(node.operand)
        return node
    end

    function visitor.visit_binary(self, node) --[[@diagnostic disable-line]]
        s = s .. '('
        self:visit(node.left)
        s = s .. ' ' .. node.op .. ' '
        self:visit(node.right)
        s = s .. ')'
        return node
    end

    function visitor.visit_conditional(self, node) --[[@diagnostic disable-line]]
        self:visit(node.condition)
        s = s .. ' ? '
        self:visit(node.then_branch)
        s = s .. ' : '
        self:visit(node.else_branch)
        return node
    end

    visitor:visit(ast)

    return s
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

--- @param ast CompilerAstNode
--- @param op CompilerBinaryOperator
--- @param inverse_op CompilerBinaryOperator?
function utils.flatten_operators(ast, op, inverse_op)
    --- @type CompilerNodeWithOperator[]
    local result = {}
    local inverse = false

    local function add(node)
        table.insert(result, {
            op = (inverse and inverse_op or op),
            node = node,
        })
    end

    local visitor = table.deep_copy(default_visitor)

    function visitor.visit_integer(self, node) --[[@diagnostic disable-line]]
        add(node)
        return node
    end

    function visitor.visit_boolean(self, node) --[[@diagnostic disable-line]]
        add(node)
        return node
    end

    function visitor.visit_identifier(self, node) --[[@diagnostic disable-line]]
        add(node)
        return node
    end

    function visitor.visit_signal(self, node) --[[@diagnostic disable-line]]
        add(node)
        return node
    end

    function visitor.visit_tag(self, node) --[[@diagnostic disable-line]]
        add(node)
        return node
    end

    function visitor.visit_call(self, node) --[[@diagnostic disable-line]]
        add(node)
        return node
    end

    function visitor.visit_intrinsic(self, node) --[[@diagnostic disable-line]]
        add(node)
        return node
    end

    --- @param node CompilerAstNode
    local function same_kind(node)
        if node.type ~= ast.type then
            return false
        end
        if op == '!=' and node.kind == 'binary' then
            return node.left.type == 'boolean' and node.right.type == 'boolean'
        end
        return true
    end

    function visitor.visit_unary(self, node) --[[@diagnostic disable-line]]
        if not same_kind(node) then
            add(node)
        elseif node.op == op then
            self:visit(node.operand)
        elseif inverse_op and node.op == inverse_op then
            local old_inverse = inverse
            inverse = not inverse
            self:visit(node.operand)
            inverse = old_inverse
        else
            add(node)
        end

        return node
    end

    function visitor.visit_binary(self, node) --[[@diagnostic disable-line]]
        if not same_kind(node) then
            add(node)
        elseif node.op == op then
            self:visit(node.left)
            self:visit(node.right)
        elseif inverse_op and node.op == inverse_op then
            self:visit(node.left)

            local old_inverse = inverse
            inverse = not inverse
            self:visit(node.right)
            inverse = old_inverse
        else
            add(node)
        end

        return node
    end

    function visitor.visit_conditional(self, node) --[[@diagnostic disable-line]]
        add(node)
        return node
    end

    visitor:visit(ast)

    return result
end


--- @generic T: boolean|integer
--- @param node CompilerAstNodeIntrinsic
--- @param expansion {op: CompilerBinaryOperator, identity: T}
function utils.expand_general_intrinsic(node, expansion)
    local current

    for _,arg in ipairs(node.arguments) do
        if current then
            --- @type CompilerAstNodeBinary
            current = {
                kind = 'binary',
                type = node.type, --[[@diagnostic disable-line]]
                left = current,
                right = arg,
                op = expansion.op,
                pos = node.pos,
            }
        else
            current = arg
        end
    end

    if current then
        return current
    end

    return utils.make_constant(expansion.identity, node.pos)
end

utils.two_point_one = (helpers.compare_versions(helpers.game_version, '2.1.0') >= 0)

return utils
