local boolean_normalization = require('lib.compiler.optimizer.boolean-normalization')
local comparison_isolation = require('lib.compiler.optimizer.comparison-isolation')
local constant_folding = require('lib.compiler.optimizer.constant-folding')
local deduplication = require('lib.compiler.optimizer.deduplication')
local flattening = require('lib.compiler.optimizer.flattening')
local intrinsic_expansion = require('lib.compiler.optimizer.intrinsic-expansion')
local rebalancing = require('lib.compiler.optimizer.rebalancing')
local unary_reduction = require('lib.compiler.optimizer.unary-reduction')
local utils = require('lib.compiler.utils')

local optimizer = {}

local MAX_ROUNDS = 8

--- @param node CompilerAstNode
function optimizer.constant_folding(node)
    return constant_folding:visit(node)
end

--- @param node CompilerAstNode
--- @return CompilerAstNode
local function simplify_round(node)
    node = unary_reduction:visit(node)
    node = constant_folding:visit(node)

    node = flattening:visit(node)
    node = constant_folding:visit(node)

    node = comparison_isolation:visit(node)
    node = constant_folding:visit(node)

    return node
end

--- @param node CompilerAstNode
function optimizer.optimize(node)
    node = constant_folding:visit(node)

    node = intrinsic_expansion:visit(node)

    for _ = 1, MAX_ROUNDS do
        local previous = node
        node = simplify_round(node)
        if utils.compare_ast(previous, node) then
            break
        end
    end

    node = intrinsic_expansion:visit(node)
    node = rebalancing:visit(node)
    node = constant_folding:visit(node)

    node = boolean_normalization:visit(node)

    node = comparison_isolation:visit(node)
    node = constant_folding:visit(node)
    node = boolean_normalization:visit(node)

    node = deduplication(node)

    return node
end

return optimizer
