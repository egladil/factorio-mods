-- Phase 4: net assignment. Decides, for every combinator, what each of its two input colors is wired to,
-- and patches every read with the final signal and (always explicit) circuit networks.
--
-- A consumer input color carries exactly one of:
--   {kind='ext'}            the external red/green input (red on red, green on green)
--   {kind='bus'}            the shared bus of scalar intermediates (unique temporary names)
--   {kind='ded', src=op}    the dedicated net of one producer (vectors, private delay links)
-- so a wildcard read can only ever see what its own networks select.

local ir = require('lib.compiler.codegen.blueprint.ir')
local latency = require('lib.compiler.codegen.blueprint.latency')
local op_kinds = require('lib.compiler.codegen.blueprint.op-kinds')

local nets = {}

--- @param ctx table
function nets.assign(ctx)
    for _, op in ipairs(ctx.ops) do
        local kind = op_kinds.get(op.kind)
        op.slots = {}

        if kind.input_model ~= 'none' then
            local ext = {red = false, green = false}
            local bus = false
            --- @type table[]
            local dedicated = {}
            local seen = {}

            for _, read in ipairs(op.reads) do
                local operand = read.operand
                if operand.source == 'external' then
                    ext.red = ext.red or operand.networks.red
                    ext.green = ext.green or operand.networks.green
                elseif operand.op.placement == 'bus' then
                    bus = true
                elseif not seen[operand.op] then
                    seen[operand.op] = true
                    dedicated[#dedicated + 1] = operand.op
                end
            end

            local slots = op.slots
            if ext.red then
                slots.red = {kind = 'ext'}
            end
            if ext.green then
                slots.green = {kind = 'ext'}
            end

            local function claim(slot)
                for _, color in ipairs({'red', 'green'}) do
                    if not slots[color] then
                        slots[color] = slot
                        return color
                    end
                end
                error({
                    message = 'This combinator would need more than two distinct circuit inputs (a bus value and several vectors). Split the expression.',
                    pos = op.pos,
                })
            end

            local bus_color = bus and claim({kind = 'bus'}) or nil
            --- @type table<table, string>
            local color_of = {}
            for _, producer in ipairs(dedicated) do
                color_of[producer] = claim({kind = 'ded', src = producer})
            end

            for _, read in ipairs(op.reads) do
                local operand = read.operand
                local signal, networks
                if operand.source == 'external' then
                    signal = operand.signal
                    networks = {red = operand.networks.red, green = operand.networks.green}
                else
                    local color = operand.op.placement == 'bus' and bus_color or color_of[operand.op]
                    signal = read.signal_override or latency.signal_of(operand.op)
                    networks = {red = color == 'red', green = color == 'green'}
                end
                for _, patch in ipairs(read.patches) do
                    patch.tbl[patch.sig] = signal
                    patch.tbl[patch.net] = networks
                end
            end
        end
    end
end

return nets
