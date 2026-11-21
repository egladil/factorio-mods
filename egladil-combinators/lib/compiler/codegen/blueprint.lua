-- Compiles a resolved and optimized expression to a network of vanilla combinators.
-- The phases live in lib/compiler/codegen/blueprint/:
--   lowering -> latency (delay chains) -> placement + temporaries -> nets (input colors) -> emit

local ir = require('lib.compiler.codegen.blueprint.ir')
local lowering = require('lib.compiler.codegen.blueprint.lowering')
local signals = require('lib.compiler.codegen.blueprint.signals')
local latency = require('lib.compiler.codegen.blueprint.latency')
local nets = require('lib.compiler.codegen.blueprint.nets')
local emit = require('lib.compiler.codegen.blueprint.emit')

--- @param ast CompilerAstNode
--- @param options CompilerBlueprintCodegenOptions?
--- @return CompilerBlueprint
local function compile(ast, options)
    local ctx = ir.new_ctx(ast, options)
    local _, reserved = lowering.lower_root(ctx, ast)
    ir.sort_topologically(ctx)
    signals.new_pool(ctx, reserved)
    latency.run(ctx)
    latency.place(ctx)
    nets.assign(ctx)

    local result = emit.build(ctx)
    result.temporary_count = ctx.temp_count

    local stats = {bus_values = 0, delay_steps = 0, tapped_delays = 0}
    for _, op in ipairs(ctx.ops) do
        if op.kind == 'delay' then
            stats.delay_steps = stats.delay_steps + 1
            if op.tapped then
                stats.tapped_delays = stats.tapped_delays + 1
            end
        elseif op.placement == 'bus' then
            stats.bus_values = stats.bus_values + 1
        end
    end
    result.stats = stats
    return result
end

return setmetatable({
    compile = compile,
    register_intrinsic = lowering.register_intrinsic,
}, {
    __call = function(_, ast, options)
        return compile(ast, options)
    end,
})
