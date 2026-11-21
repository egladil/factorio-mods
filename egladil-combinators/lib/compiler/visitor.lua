
--- @type CompilerAstVisitor
local visitor = {}

function visitor.visit_integer(self, node)
    return node
end

function visitor.visit_boolean(self, node)
    return node
end

function visitor.visit_identifier(self, node)
    return node
end

function visitor.visit_signal(self, node)
    return node
end

function visitor.visit_tag(self, node)
    return node
end

function visitor.visit_call(self, node)
    local args = self:visit_all(node.arguments)
    for i, arg in ipairs(node.arguments) do
        if args[i] ~= arg then
            --- @type CompilerAstNodeCall
            return {
                kind = node.kind,
                name = node.name,
                type = node.type,
                arguments = args,
                pos = node.pos,
            }
        end
    end

    return node
end

function visitor.visit_intrinsic(self, node)
    local args = self:visit_all(node.arguments)
    for i, arg in ipairs(node.arguments) do
        if args[i] ~= arg then
            --- @type CompilerAstNodeIntrinsic
            return {
                kind = node.kind,
                name = node.name,
                type = node.type,
                arguments = args,
                pos = node.pos,
            }
        end
    end

    return node
end

function visitor.visit_unary(self, node)
    local operand = self:visit(node.operand)
    if operand ~= node.operand then
        --- @type CompilerAstNodeUnary
        return {
            kind = node.kind,
            type = node.type,
            op = node.op,
            operand = operand,
            pos = node.pos,
        }
    end

    return node
end

function visitor.visit_binary(self, node)
    local left = self:visit(node.left)
    local right = self:visit(node.right)

    if left ~= node.left or right ~= node.right then
        --- @type CompilerAstNodeBinary
        return {
            kind = node.kind,
            type = node.type,
            op = node.op,
            left = left,
            right = right,
            pos = node.pos,
        }
    end

    return node
end

function visitor.visit_conditional(self, node)
    local condition = self:visit(node.condition)
    local then_branch = self:visit(node.then_branch)
    local else_branch = self:visit(node.else_branch)

    if condition ~= node.condition or then_branch ~= node.then_branch or else_branch ~= node.else_branch then
        --- @type CompilerAstNodeConditional
        return {
            kind = node.kind,
            type = node.type,
            condition = condition,
            then_branch = then_branch,
            else_branch = else_branch,
            pos = node.pos,
        }
    end

    return node
end

function visitor.visit(self, node)
    if node.kind == 'integer' then
        return self:visit_integer(node)
    elseif node.kind == 'boolean' then
        return self:visit_boolean(node)
    elseif node.kind == 'identifier' then
        return self:visit_identifier(node)
    elseif node.kind == 'signal' then
        return self:visit_signal(node)
    elseif node.kind == 'tag' then
        return self:visit_tag(node)
    elseif node.kind == 'call' then
        return self:visit_call(node)
    elseif node.kind == 'intrinsic' then
        return self:visit_intrinsic(node)
    elseif node.kind == 'unary' then
        return self:visit_unary(node)
    elseif node.kind == 'binary' then
        return self:visit_binary(node)
    elseif node.kind == 'conditional' then
        return self:visit_conditional(node)
    else
        error('Unexpected node kind: ' .. node.kind --[[@as string?]])
    end
end

function visitor.visit_all(self, nodes)
    --- @type CompilerAstNode[]
    local result = {}

    for _, node in ipairs(nodes) do
        table.insert(result, self:visit(node))
    end

    return result
end

return visitor
