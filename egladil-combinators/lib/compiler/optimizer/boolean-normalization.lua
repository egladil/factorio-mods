
local utils = require('lib.compiler.utils')
local unary_reduction = require('lib.compiler.optimizer.unary-reduction')
local default_visitor = require('lib.compiler.visitor')

local visitor = table.deep_copy(default_visitor)

local INT_MIN = -2147483648
local INT_MAX = 2147483647

local MAX_CONJUNCTIONS = 256
local too_large = {}

--- @type table<CompilerBinaryOperator, CompilerBinaryOperator>
local swapped_comparisons = {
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

--- @class CompilerLiteral
--- @field node CompilerAstNode
--- @field negation CompilerAstNode

--- @alias CompilerConjunction CompilerLiteral[]
--- @alias CompilerDnf CompilerConjunction[]

--- @param node CompilerAstNode
--- @return CompilerAstNodeUnary
local function make_not(node)
    --- @type CompilerAstNodeUnary
    return {
        kind = 'unary',
        type = 'boolean',
        op = '!',
        operand = node,
        pos = node.pos,
    }
end

--- @param op '&&'|'||'
--- @param left CompilerAstNode
--- @param right CompilerAstNode
--- @param pos CompilerPosition
--- @return CompilerAstNodeBinary
local function make_logical(op, left, right, pos)
    --- @type CompilerAstNodeBinary
    return {
        kind = 'binary',
        type = 'boolean',
        op = op,
        left = left,
        right = right,
        pos = pos,
    }
end

--- @param node CompilerAstNode
local function is_comparison(node)
    return node.kind == 'binary' and swapped_comparisons[node.op] ~= nil
        and node.left.type ~= 'boolean' and node.right.type ~= 'boolean'
end

--- @param node CompilerAstNode
--- @return boolean
local function is_plain_signal(node)
    if node.kind == 'signal' then
        return not (node.signal.type == 'virtual' and wildcard_signals[node.signal.name])
    elseif node.kind == 'intrinsic' and wire_intrinsics[node.name] then
        return is_plain_signal(node.arguments[1])
    end
    return false
end

--- @param node CompilerAstNode
--- @return CompilerAstNode
local function negate_node(node)
    if node.kind == 'unary' and node.op == '!' then
        return node.operand
    elseif is_comparison(node) then
        return unary_reduction.negate_comparison(node --[[@as CompilerAstNodeBinary]])
    end
    return make_not(node)
end

--- @param node CompilerAstNode
--- @return CompilerLiteral
local function make_literal(node)
    return {node = node, negation = negate_node(node)}
end

--- @return CompilerDnf
local function dnf_true() return {{}} end
--- @return CompilerDnf
local function dnf_false() return {} end

--- @param dnf CompilerDnf
local function check_size(dnf)
    if #dnf > MAX_CONJUNCTIONS then
        error(too_large)
    end
    return dnf
end


--- @param node CompilerAstNode
--- @return string? key
--- @return CompilerBinaryOperator? op
--- @return integer? k
local function constant_comparison(node)
    if is_comparison(node) then
        local binary = node --[[@as CompilerAstNodeBinary]]
        if binary.right.kind == 'integer' and is_plain_signal(binary.left) then
            return utils.print_ast(binary.left), binary.op, binary.right.value
        end
    end
    return nil
end

--- @param base CompilerAstNodeBinary
--- @param op CompilerBinaryOperator
--- @param k integer
--- @return CompilerLiteral
local function constant_literal(base, op, k)
    --- @type CompilerAstNodeBinary
    local node = {
        kind = 'binary',
        type = 'boolean',
        op = op,
        left = base.left,
        right = utils.make_integer(k, base.right.pos),
        pos = base.pos,
    }
    return make_literal(node)
end

--- @param conjunction CompilerConjunction
--- @return CompilerConjunction? # nil if the conjunction is unsatisfiable
local function merge_intervals(conjunction)
    --- @type table<string, {members: {op: CompilerBinaryOperator, k: integer}[], first: integer, base: CompilerAstNodeBinary}>
    local groups = {}
    local merging = false
    --- @type table<integer, string>
    local key_of = {}

    for index, literal in ipairs(conjunction) do
        local key, op, k = constant_comparison(literal.node)
        if key then
            key_of[index] = key
            local group = groups[key]
            if not group then
                group = {members = {}, first = index, base = literal.node --[[@as CompilerAstNodeBinary]]}
                groups[key] = group
            else
                merging = true
            end
            table.insert(group.members, {op = op, k = k})
        end
    end

    if not merging then
        return conjunction
    end

    --- @type table<string, CompilerLiteral[]|false>
    local emitted = {}
    for key, group in pairs(groups) do
        if #group.members > 1 then
            local lo, hi = INT_MIN, INT_MAX
            --- @type table<integer, true>
            local excluded = {}
            for _, member in ipairs(group.members) do
                local op, k = member.op, member.k
                if op == '>' then lo = math.max(lo, k + 1)
                elseif op == '>=' then lo = math.max(lo, k)
                elseif op == '<' then hi = math.min(hi, k - 1)
                elseif op == '<=' then hi = math.min(hi, k)
                elseif op == '==' then lo = math.max(lo, k); hi = math.min(hi, k)
                else excluded[k] = true end
            end
            while lo <= hi and excluded[lo] do lo = lo + 1 end
            while hi >= lo and excluded[hi] do hi = hi - 1 end
            if lo > hi then
                return nil
            end

            --- @type CompilerLiteral[]
            local literals = {}
            if lo == hi then
                table.insert(literals, constant_literal(group.base, '==', lo))
            else
                if lo > INT_MIN then
                    table.insert(literals, constant_literal(group.base, '>', lo - 1))
                end
                if hi < INT_MAX then
                    table.insert(literals, constant_literal(group.base, '<', hi + 1))
                end
                --- @type integer[]
                local holes = {}
                for k in pairs(excluded) do
                    if k > lo and k < hi then
                        table.insert(holes, k)
                    end
                end
                table.sort(holes)
                for _, k in ipairs(holes) do
                    table.insert(literals, constant_literal(group.base, '!=', k))
                end
            end
            emitted[key] = literals
        end
    end

    --- @type CompilerConjunction
    local result = {}
    for index, literal in ipairs(conjunction) do
        local key = key_of[index]
        local group = key and groups[key]
        if group and #group.members > 1 then
            if group.first == index then
                for _, merged in ipairs(emitted[key] --[[@as CompilerLiteral[] ]]) do
                    table.insert(result, merged)
                end
            end
        else
            table.insert(result, literal)
        end
    end

    return result
end


--- @param a CompilerConjunction
--- @param b CompilerConjunction
--- @return CompilerConjunction?
local function conjunction_and(a, b)
    --- @type CompilerConjunction
    local result = {}
    for _, literal in ipairs(a) do
        table.insert(result, literal)
    end
    for _, literal in ipairs(b) do
        local duplicate = false
        for _, other in ipairs(result) do
            if utils.compare_ast(other.node, literal.node) then
                duplicate = true
                break
            elseif utils.compare_ast(other.node, literal.negation) then
                return nil
            end
        end
        if not duplicate then
            table.insert(result, literal)
        end
    end
    return merge_intervals(result)
end

--- @param conjunction CompilerConjunction
--- @param other CompilerConjunction
--- @return boolean # every literal of `conjunction` is in `other`
local function is_subset(conjunction, other)
    for _, literal in ipairs(conjunction) do
        local found = false
        for _, candidate in ipairs(other) do
            if utils.compare_ast(literal.node, candidate.node) then
                found = true
                break
            end
        end
        if not found then
            return false
        end
    end
    return true
end

--- @param dnf CompilerDnf
--- @return CompilerDnf
local function absorb(dnf)
    --- @type CompilerDnf
    local result = {}
    for i, conjunction in ipairs(dnf) do
        local redundant = false
        for j, other in ipairs(dnf) do
            if i ~= j and is_subset(other, conjunction) and (j < i or not is_subset(conjunction, other)) then
                redundant = true
                break
            end
        end
        if not redundant then
            table.insert(result, conjunction)
        end
    end
    return result
end

--- @param dnf CompilerDnf
--- @return CompilerDnf
local function simplify(dnf)
    for _, conjunction in ipairs(dnf) do
        if #conjunction == 0 then
            return dnf_true()
        end
    end
    return absorb(dnf)
end

--- @param a CompilerDnf
--- @param b CompilerDnf
--- @return CompilerDnf
local function dnf_or(a, b)
    --- @type CompilerDnf
    local result = {}
    for _, conjunction in ipairs(a) do
        table.insert(result, conjunction)
    end
    for _, conjunction in ipairs(b) do
        table.insert(result, conjunction)
    end
    if #result > 32 then
        result = simplify(result)
    end
    return check_size(result)
end

--- @param a CompilerDnf
--- @param b CompilerDnf
--- @return CompilerDnf
local function dnf_and(a, b)
    --- @type CompilerDnf
    local result = {}
    for _, left in ipairs(a) do
        for _, right in ipairs(b) do
            local conjunction = conjunction_and(left, right)
            if conjunction then
                table.insert(result, conjunction)
            end
        end
        check_size(result)
    end
    if #result > 32 then
        result = simplify(result)
    end
    return check_size(result)
end


--- @class CompilerDnfContext
--- @field visitor CompilerAstVisitor
--- @field cache table<CompilerAstNode, {positive: CompilerDnf, negative: CompilerDnf}>
--- @field memo table<boolean, table<CompilerAstNode, CompilerDnf>> dnf() results per node and polarity

--- @param node CompilerAstNode
--- @param name string
local function is_boolean_intrinsic(node, name)
    return node.kind == 'intrinsic' and node.type == 'boolean' and node.name == name
end

local dnf

--- @param node CompilerAstNode
--- @param context CompilerDnfContext
--- @return CompilerDnf positive
--- @return CompilerDnf negative
local function leaf_dnf(node, context)
    local cached = context.cache[node]
    if cached then
        return cached.positive, cached.negative
    end

    --- @type CompilerDnf, CompilerDnf
    local positive, negative

    if is_comparison(node) then
        local binary = node --[[@as CompilerAstNodeBinary]]
        local left = context.visitor:visit(binary.left)
        local right = context.visitor:visit(binary.right)

        if left.kind == 'conditional' or right.kind == 'conditional' then
            local conditional = (left.kind == 'conditional' and left or right) --[[@as CompilerAstNodeConditional]]
            --- @param branch CompilerAstNode
            local function with_branch(branch)
                --- @type CompilerAstNodeBinary
                return {
                    kind = 'binary',
                    type = 'boolean',
                    op = binary.op,
                    left = (conditional == left) and branch or left,
                    right = (conditional == left) and right or branch,
                    pos = binary.pos,
                }
            end
            local expanded = make_logical('||',
                make_logical('&&', conditional.condition, with_branch(conditional.then_branch), binary.pos),
                make_logical('&&', make_not(conditional.condition), with_branch(conditional.else_branch), binary.pos),
                binary.pos)
            positive = dnf(expanded, false, context)
            negative = dnf(expanded, true, context)
        else
            if left ~= binary.left or right ~= binary.right then
                binary = utils.copy_node(binary)
                binary.left = left
                binary.right = right
            end
            if left.const and not right.const then
                binary = utils.copy_node(binary)
                binary.op = swapped_comparisons[binary.op]
                binary.left = right
                binary.right = left
            end
            local literal = make_literal(binary)
            positive = {{literal}}
            negative = {{{node = literal.negation, negation = literal.node}}}
        end
    else
        local literal = make_literal(node)
        positive = {{literal}}
        negative = {{{node = literal.negation, negation = literal.node}}}
    end

    context.cache[node] = {positive = positive, negative = negative}
    return positive, negative
end

--- @param node CompilerAstNode
--- @param negated boolean
--- @param context CompilerDnfContext
--- @return CompilerDnf
local dnf_uncached

--- @param node CompilerAstNode
--- @param negated boolean
--- @param context CompilerDnfContext
--- @return CompilerDnf
dnf = function(node, negated, context)
    local memo = context.memo[negated]
    local result = memo[node]
    if not result then
        result = dnf_uncached(node, negated, context)
        memo[node] = result
    end
    return result
end

--- @param node CompilerAstNode
--- @param negated boolean
--- @param context CompilerDnfContext
--- @return CompilerDnf
dnf_uncached = function(node, negated, context)
    local kind = node.kind

    if kind == 'boolean' then
        if node.value ~= negated then
            return dnf_true()
        end
        return dnf_false()
    elseif kind == 'unary' and node.op == '!' then
        return dnf(node.operand, not negated, context)
    elseif kind == 'binary' and node.op == '&&' then
        if negated then
            return dnf_or(dnf(node.left, true, context), dnf(node.right, true, context))
        end
        return dnf_and(dnf(node.left, false, context), dnf(node.right, false, context))
    elseif kind == 'binary' and node.op == '||' then
        if negated then
            return dnf_and(dnf(node.left, true, context), dnf(node.right, true, context))
        end
        return dnf_or(dnf(node.left, false, context), dnf(node.right, false, context))
    elseif kind == 'binary' and (node.op == '==' or node.op == '!=')
        and node.left.type == 'boolean' and node.right.type == 'boolean' then
        local equal = (node.op == '==') ~= negated
        local left_positive, left_negative = dnf(node.left, false, context), dnf(node.left, true, context)
        local right_positive, right_negative = dnf(node.right, false, context), dnf(node.right, true, context)
        if equal then
            return dnf_or(dnf_and(left_positive, right_positive), dnf_and(left_negative, right_negative))
        end
        return dnf_or(dnf_and(left_positive, right_negative), dnf_and(left_negative, right_positive))
    elseif kind == 'conditional' and node.type == 'boolean' then
        local condition_positive = dnf(node.condition, false, context)
        local condition_negative = dnf(node.condition, true, context)
        return dnf_or(
            dnf_and(condition_positive, dnf(node.then_branch, negated, context)),
            dnf_and(condition_negative, dnf(node.else_branch, negated, context)))
    elseif is_boolean_intrinsic(node, 'and') or is_boolean_intrinsic(node, 'or') then
        local conjunction = (node.name == 'and') ~= negated
        local result = conjunction and dnf_true() or dnf_false()
        for _, argument in ipairs(node.arguments) do
            local sub = dnf(argument, negated, context)
            result = conjunction and dnf_and(result, sub) or dnf_or(result, sub)
        end
        return result
    elseif is_boolean_intrinsic(node, 'xor') then
        local odd, even = dnf_false(), dnf_true()
        for _, argument in ipairs(node.arguments) do
            local argument_positive = dnf(argument, false, context)
            local argument_negative = dnf(argument, true, context)
            local new_odd = dnf_or(dnf_and(odd, argument_negative), dnf_and(even, argument_positive))
            local new_even = dnf_or(dnf_and(odd, argument_positive), dnf_and(even, argument_negative))
            odd, even = new_odd, new_even
        end
        return negated and even or odd
    end

    local positive, negative = leaf_dnf(node, context)
    return negated and negative or positive
end

--- @param dnf_list CompilerDnf
--- @param pos CompilerPosition
--- @return CompilerAstNode
local function build_tree(dnf_list, pos)
    if #dnf_list == 0 then
        return utils.make_boolean(false, pos)
    end

    --- @type CompilerAstNode?
    local result
    for _, conjunction in ipairs(dnf_list) do
        if #conjunction == 0 then
            return utils.make_boolean(true, pos)
        end
        --- @type CompilerAstNode?
        local group
        for _, literal in ipairs(conjunction) do
            group = group and make_logical('&&', group, literal.node, pos) or literal.node
        end
        result = result and make_logical('||', result, group, pos) or group
    end

    return result --[[@as CompilerAstNode]]
end

--- @param self CompilerAstNodeVisitor
--- @param node CompilerAstNode
--- @param fallback fun(self: CompilerAstNodeVisitor, node: CompilerAstNode): CompilerAstNode
local function convert(self, node, fallback)
    --- @type CompilerDnfContext
    local context = {visitor = self, cache = {}, memo = {[false] = {}, [true] = {}}}
    local ok, result = pcall(function()
        return build_tree(simplify(dnf(node, false, context)), node.pos)
    end)
    if ok then
        return result
    elseif result == too_large then
        return fallback(self, node)
    end
    error(result, 0)
end

local default_visit_intrinsic = visitor.visit_intrinsic
function visitor.visit_intrinsic(self, node) --[[@diagnostic disable-line]]
    if node.type == 'boolean' and (node.name == 'and' or node.name == 'or' or node.name == 'xor') then
        return convert(self, node, default_visit_intrinsic)
    end
    return default_visit_intrinsic(self, node)
end

local default_visit_unary = visitor.visit_unary
function visitor.visit_unary(self, node) --[[@diagnostic disable-line]]
    if node.op == '!' then
        return convert(self, node, default_visit_unary)
    end
    return default_visit_unary(self, node)
end

local default_visit_binary = visitor.visit_binary
function visitor.visit_binary(self, node) --[[@diagnostic disable-line]]
    if node.type == 'boolean' then
        return convert(self, node, default_visit_binary)
    end
    return default_visit_binary(self, node)
end

local default_visit_conditional = visitor.visit_conditional
function visitor.visit_conditional(self, node) --[[@diagnostic disable-line]]
    if node.type == 'boolean' then
        return convert(self, node, default_visit_conditional)
    end
    return default_visit_conditional(self, node)
end

return visitor
