-- Registry of combinator op kinds. No phase hard-codes the set of kinds: they all consult this registry.
-- Adding a selector-backed op (sort, select, count, ...) needs a lowering function, a registry entry here
-- and a resolver entry, and nothing else.

--- @type table<string, CompilerBlueprintOpKind>
local kinds = {}

local function op_shape(op)
    return op.shape
end

--- @param name string
--- @param def CompilerBlueprintOpKind
local function register(name, def)
    kinds[name] = def
end

--- @type CompilerBlueprintOpKind
local arithmetic = {
    combinator = 'arithmetic_combinator',
    input_model = 'per_operand',
    shape = op_shape,
    emit = function(op)
        return {arithmetic_conditions = op.cb}
    end,
}

register('arithmetic', arithmetic)
-- arithmetic-backed helpers
register('delay', arithmetic)   -- x + 0 -> x, one tick
register('rename', arithmetic)  -- x + 0 -> y, each + 0 -> y

register('decider', {
    combinator = 'decider_combinator',
    input_model = 'per_operand',
    shape = op_shape,
    emit = function(op)
        return {decider_conditions = op.cb}
    end,
})

register('constant', {
    combinator = 'constant_combinator',
    input_model = 'none',
    shape = function() return 'scalar' end,
    emit = function(op)
        return {sections = op.cb.sections}
    end,
})

return {
    kinds = kinds,
    register = register,
    --- @param name string
    --- @return CompilerBlueprintOpKind
    get = function(name)
        return assert(kinds[name], 'unknown op kind ' .. tostring(name))
    end,
}
