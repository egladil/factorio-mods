local default_visitor = require('lib.compiler.visitor')
local ast_utils = require('lib.compiler.utils.ast')

local utils = {}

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

    return ast_utils.make_constant(expansion.identity, node.pos)
end

return utils
