
local utils = require('lib.compiler.utils')
local default_visitor = require('lib.compiler.visitor')

--- @param ast CompilerAstNode
--- @param options CompilerBlueprintCodegenOptions?
--- @return CompilerBlueprint
local function compile(ast, options)
    local visitor = table.deep_copy(default_visitor)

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

    local default_visit_call = visitor.visit_call
    function visitor.visit_call(self, node)
        node = default_visit_call(self, node) --[[@as CompilerAstNodeCall]]
        return node
    end

    local default_visit_intrinsic = visitor.visit_intrinsic
    function visitor.visit_intrinsic(self, node)
        node = default_visit_intrinsic(self, node) --[[@as CompilerAstNodeIntrinsic]]
        return node
    end

    local default_visit_unary = visitor.visit_unary
    function visitor.visit_unary(self, node)
        node = default_visit_unary(self, node) --[[@as CompilerAstNodeUnary]]
        return node
    end

    local default_visit_binary = visitor.visit_binary
    function visitor.visit_binary(self, node)
        node = default_visit_binary(self, node) --[[@as CompilerAstNodeBinary]]
        return node
    end

    local default_visit_conditional = visitor.visit_conditional
    function visitor.visit_conditional(self, node)
        node = default_visit_conditional(self, node) --[[@as CompilerAstNodeConditional]]
        return node
    end

    --- @type CompilerBlueprint
    return {
    }
end

return compile
x
