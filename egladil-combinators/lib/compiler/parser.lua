-- Lua 5.1+
-- Parses integer expressions with C-like precedence, functions, and
-- Factorio-style rich-text tags.
--
-- AST node shapes:
--   { kind = 'integer', value = 42 }
--   { kind = 'identifier', name = 'x' }
--   { kind = 'tag', name = 'item', value = 'iron-plate', quality = 'uncommon' }
--   { kind = 'call', name = 'max', arguments = { ... } }
--   { kind = 'unary', op = '-', operand = ... }
--   { kind = 'binary', op = '+', left = ..., right = ... }
--   { kind = 'conditional', condition = ..., then_branch = ..., else_branch = ... }

local M = {}


--- @type table<CompilerUnaryOperator|CompilerBinaryOperator, 'boolean'|'number'>
local operator_type = {
    ['&&'] = 'boolean',
    ['||'] = 'boolean',
    ['=='] = 'boolean',
    ['!='] = 'boolean',
    ['<'] = 'boolean',
    ['<='] = 'boolean',
    ['>'] = 'boolean',
    ['>='] = 'boolean',
    ['*'] = 'number',
    ['/'] = 'number',
    ['+'] = 'number',
    ['-'] = 'number',
    ['%'] = 'number',
    ['&'] = 'number',
    ['|'] = 'number',
    ['^'] = 'number',
    ['<<'] = 'number',
    ['>>'] = 'number',
    ['!'] = 'boolean',
    ['~'] = 'number',
}


--- @param input string
--- @return CompilerToken[]?, CompilerError?
local function tokenize(input)
    --- @type CompilerToken[]
    local tokens = {}
    local i, n = 1, #input

    --- @param kind CompilerTokenKind
    --- @param value CompilerTokenValue
    --- @param pos integer
    local function add(kind, value, pos)
        tokens[#tokens + 1] = {
            kind = kind,
            value = value,
            pos = pos,
        }
    end

    while i <= n do
        local c = input:sub(i, i)

        if c:match('%s') then
            i = i + 1

        elseif c == '\'' then
            local close = input:find('\'', i + 1, true)
            if not close then
                return nil, {message = ('Unclosed escaped identifier at position %d'):format(i), pos = i}
            end

            local value = input:sub(i + 1, close - 1)
            add('identifier', value, i + 1)
            i = close + 1

        elseif c == '[' then
            local close = input:find(']', i + 1, true)
            if not close then
                return nil, {message = ('Unclosed rich-text tag at position %d'):format(i), pos = i}
            end

            local body = input:sub(i + 1, close - 1)
            local name, payload = body:match('^([%a][%w%-]*)=(.*)$')
            if not name then
                name = body:match('^([%a][%w%-]*)$')
            end

            if not name then
                return nil, {message = ('Invalid rich-text tag at position %d'):format(i), pos = i}
            end

            add('tag', { name = name, payload = payload, value = input:sub(i, close) }, i)
            i = close + 1

        elseif c:match('%d') then
            local rest = input:sub(i)
            local value = rest:match('^(0[xX][%da-fA-F]+)')
                or rest:match('^(0[bB][01]+)')
                or rest:match('^(%d+)')

            add('integer', value, i)
            i = i + #value

        elseif c:match('[%a_]') then
            local value = input:sub(i):match('^([%a_][%w_]*)')
            add('identifier', value, i)
            i = i + #value

        else
            -- Check longer operators first.
            local op =
                input:sub(i, i + 1) == '||' and '||'
                or input:sub(i, i + 1) == '&&' and '&&'
                or input:sub(i, i + 1) == '==' and '=='
                or input:sub(i, i + 1) == '!=' and '!='
                or input:sub(i, i + 1) == '<=' and '<='
                or input:sub(i, i + 1) == '>=' and '>='
                or input:sub(i, i + 1) == '<<' and '<<'
                or input:sub(i, i + 1) == '>>' and '>>'

            if op then
                add('symbol', op, i)
                i = i + #op
            elseif c:match('[%(%)%?,:]') or c:match('[+*/%%<>&|^!~%-]') then
                add('symbol', c, i)
                i = i + 1
            else
                return nil, {message = ('Unexpected character %q at position %d'):format(c, i), pos = i}
            end
        end
    end

    add('eof', '', n + 1)
    return tokens
end

--- @param input string
--- @return CompilerAstNode
function M.parse(input)
    local tokens, lex_error = tokenize(input)
    if not tokens then
        error(lex_error)
    end

    local index = 1

    local function peek()
        return tokens[index]
    end

    local function take(value)
        local token = peek()
        if value == nil or token.value == value then
            index = index + 1
            return token
        end
        return nil
    end

    local function expect(value)
        local token = take(value)
        if not token then
            local got = peek()
            error({message = ('Expected %q at position %d, got %q'):format(value, got.pos, got.value), pos = got.pos}, 0)
        end
        return token
    end

    -- Split only a trailing quality parameter. Commas elsewhere remain
    -- part of the value (e.g. GPS coordinates or color components).
    --- @param pos CompilerPosition
    local function make_tag(tag, pos)
        local value, quality

        if tag.payload ~= nil then
            value = tag.payload
            local before, q = value:match('^(.*),quality=([%w%-_]+)$')
            if before then
                value, quality = before, q
            end
        end

        --- @type CompilerAstNodeTag
        return {
            kind = 'tag',
            name = tag.name,
            value = value,
            quality = quality,
            pos = pos,
        }
    end

    --- @param token CompilerToken
    local function make_pos(token)
        local start = token.pos
        local finish = token.pos + (token.kind == 'tag' and #token.value.value or #token.value)
        --- @type CompilerPosition
        return {
            main = {start = start, finish = finish},
            inclusive = {start = start, finish = finish},
            extended = {start = start, finish = finish},
        }
    end

    local parse_expression

    local function parse_primary()
        local token = peek()

        if token.kind == 'integer' then
            take()

            local text = token.value
            local base, digits
            if text:match('^0[xX]') then
                base, digits = 16, text:sub(3)
            elseif text:match('^0[bB]') then
                base, digits = 2, text:sub(3)
            else
                base, digits = 10, text
            end

            local value = tonumber(digits, base)
            if not value then
                error({message = ("Invalid integer %q at position %d"):format(text, token.pos), pos = token.pos}, 0)
            end

            --- @type CompilerAstNodeInteger
            return {
                kind = 'integer',
                type = 'number',
                const = true,
                value = value,
                pos = make_pos(token),
            }
        elseif token.kind == 'tag' then
            take()
            return make_tag(token.value, make_pos(token))
        elseif token.value == '(' then
            take('(')
            local expr = parse_expression(0)
            local tokend = expect(')')
            expr.pos.extended = {start = token.pos, finish = tokend.pos + #tokend.value}
            return expr
        elseif token.kind == 'identifier' then
            take()
            local name = token.value

            if take('(') then
                local args = {}
                local tokend = take(')')
                if not tokend then
                    repeat
                        args[#args + 1] = parse_expression(0)
                    until not take(',')

                    tokend = expect(')')
                end

                --- @type CompilerAstNodeCall
                local call = {
                    kind = 'call',
                    name = name,
                    arguments = args,
                    pos = make_pos(token),
                }
                call.pos.inclusive = {start = token.pos, finish = tokend.pos + #tokend.value}
                call.pos.extended = table.shallow_copy(call.pos.inclusive)
                return call
            end

            --- @type CompilerAstNodeIdentifier
            return {
                kind = 'identifier',
                name = name,
                pos = make_pos(token),
            }
        end

        error({message = ('Expected expression at position %d, got %q'):format(token.pos, token.value), pos = token.pos}, 0)
    end

    local unary_ops = {
        ['+'] = true,
        ['-'] = true,
        ['!'] = true,
        ['~'] = true,
    }

    local function parse_unary()
        local token = peek() --[[@as CompilerTokenString]]
        if unary_ops[token.value] then
            take()
            local operand = parse_unary()
            --- @type CompilerAstNodeUnary
            local unary = {
                kind = 'unary',
                type = operator_type[token.value],
                op = token.value,
                operand = operand,
                pos = make_pos(token),
            }
            unary.pos.inclusive = {start = token.pos, finish = operand.pos.inclusive.finish}
            unary.pos.extended = table.shallow_copy(unary.pos.inclusive)
            return unary
        end
        return parse_primary()
    end

    -- Left-associative binary operators, from lower to higher precedence.
    local precedence = {
        ['||'] = 1,
        ['&&'] = 2,
        ['|']  = 3,
        ['^']  = 4,
        ['&']  = 5,
        ['=='] = 6, ['!='] = 6,
        ['<']  = 7, ['<='] = 7, ['>'] = 7, ['>='] = 7,
        ['<<'] = 8, ['>>'] = 8,
        ['+']  = 9, ['-']  = 9,
        ['*']  = 10, ['/'] = 10, ['%'] = 10,
    }

    parse_expression = function(min_precedence)
        local left = parse_unary() --[[@as CompilerAstNode]]

        while true do
            local token = peek() --[[@as CompilerTokenString]]
            local op = token.value
            local prec = precedence[op]

            if not prec or prec < min_precedence then
                break
            end

            take()
            -- +1 makes binary operators left-associative.
            local right = parse_expression(prec + 1)
            --- @type CompilerAstNodeBinary
            left = {
                kind = 'binary',
                type = operator_type[op],
                op = op,
                left = left,
                right = right,
                pos = make_pos(token),
            }
            left.pos.inclusive = {start = left.left.pos.inclusive.start, finish = left.right.pos.inclusive.finish}
            left.pos.extended = table.shallow_copy(left.pos.inclusive)
        end

        -- Conditional operator is lower precedence than all binary operators
        -- and associates right-to-left.
        if min_precedence == 0 then
            local token = take('?')
            if token then
                local then_branch = parse_expression(0)
                expect(':')
                local else_branch = parse_expression(0)

                --- @type CompilerAstNodeConditional
                left = {
                    kind = 'conditional',
                    condition = left,
                    then_branch = then_branch,
                    else_branch = else_branch,
                    pos = make_pos(token),
                }
                left.pos.inclusive = {start = left.condition.pos.inclusive.start, finish = left.else_branch.pos.inclusive.finish}
                left.pos.extended = table.shallow_copy(left.pos.inclusive)
            end
        end

        return left
    end

    local ast = parse_expression(0)
    if peek().kind ~= 'eof' then
        local token = peek()
        error({message = ('Unexpected token %q at position %d'):format(token.value, token.pos), pos = token.pos}, 0)
    end

    return ast
end

return M
