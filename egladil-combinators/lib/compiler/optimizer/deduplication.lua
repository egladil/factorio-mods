
local utils = require('lib.compiler.utils')
local default_visitor = require('lib.compiler.visitor')

--- @param ast CompilerAstNode
--- @return CompilerAstNode
local function deduplicate(ast)
    --- @type table<CompilerAstNode, integer>
    local hash_cache = {}
    --- @type table<integer, CompilerAstNode[]>
    local hash_lookup = {}

    --- @param node CompilerAstNode
    --- @return CompilerAstNode?, CompilerAstNode[]
    local function find(node)
        local h = utils.hash_ast(node, hash_cache)

        local lookup = hash_lookup[h]
        if not lookup then
            lookup = {}
            hash_lookup[h] = lookup
        end

        for _,other in pairs(lookup) do
            if other ~= node and utils.compare_ast(node, other) then
                return other, lookup
            end
        end

        return nil, lookup
    end

    local visitor = table.deep_copy(default_visitor)

    local default_visit = visitor.visit
    function visitor.visit(self, node) --[[@diagnostic disable-line]]
        local other, lookup = find(node)
        if not other then
            node = default_visit(self, node)
            other, lookup = find(node)
            if not other then
                table.insert(lookup, node)
                return node
            end
        end

        return other
    end

    return visitor:visit(ast)
end

return deduplicate
