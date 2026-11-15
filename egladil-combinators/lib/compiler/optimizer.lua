
local boolean_normalization = require('lib.compiler.optimizer.boolean-normalization')
local constant_folding = require('lib.compiler.optimizer.constant-folding')
local deduplication = require('lib.compiler.optimizer.deduplication')
local flattening = require('lib.compiler.optimizer.flattening')
local intrinsic_expansion = require('lib.compiler.optimizer.intrinsic-expansion')
local rebalancing = require('lib.compiler.optimizer.rebalancing')
local unary_reduction = require('lib.compiler.optimizer.unary-reduction')

local optimizer = {}

--- @param node CompilerAstNode
function optimizer.constant_folding(node)
    return constant_folding:visit(node)
end

--- @param node CompilerAstNode
function optimizer.optimize(node)

    node = constant_folding:visit(node)

    node = intrinsic_expansion:visit(node)

    node = unary_reduction:visit(node)
    node = constant_folding:visit(node)

    node = flattening:visit(node)
    node = constant_folding:visit(node)

    node = rebalancing:visit(node)
    node = constant_folding:visit(node)

    node = boolean_normalization:visit(node)
    node = unary_reduction:visit(node)
    node = constant_folding:visit(node)
    node = boolean_normalization:visit(node)

    node = deduplication(node)

    return node
end

return optimizer
