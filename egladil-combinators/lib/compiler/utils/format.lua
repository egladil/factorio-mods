local default_visitor = require('lib.compiler.visitor')
local signals = require('lib.compiler.utils.signals')

local utils = {}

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
    local function add_color(color, pos)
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
        local entry = signals.signal_to_entry[node.signal.type]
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

return utils
