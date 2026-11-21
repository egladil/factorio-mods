-- Phase 6: layout, control behavior emission and wiring.

local ir = require('lib.compiler.codegen.blueprint.ir')
local op_kinds = require('lib.compiler.codegen.blueprint.op-kinds')

local emit = {}

local default_names = {
    arithmetic_combinator = 'arithmetic-combinator',
    decider_combinator = 'decider-combinator',
    constant_combinator = 'constant-combinator',
    selector_combinator = 'selector-combinator',
}

local COLUMN_WIDTH = 3
local ROW_HEIGHT = 2

--- @param ctx table
--- @param key string
--- @return string
local function prototype_name(ctx, key)
    local configured = ctx.options.combinators and ctx.options.combinators[key]
    if configured == nil then
        return default_names[key]
    elseif type(configured) == 'string' then
        return configured
    end
    return configured.name
end

--- @param op table
--- @param color 'red'|'green'
--- @param side 'input'|'output'
local function connector(op, color, side)
    local ids = defines.wire_connector_id
    if op.kind == 'constant' then
        return color == 'red' and ids.circuit_red or ids.circuit_green
    end
    return ids['combinator_' .. side .. '_' .. color]
end

--- @param name string
--- @return number
local function max_wire_distance(name)
    local ok, distance = pcall(function()
        return prototypes.entity[name].get_max_circuit_wire_distance()
    end)
    if ok and type(distance) == 'number' and distance > 0 then
        return distance
    end
    return 9
end

--- @param op table
local function emit_constant(op)
    local signal = op.out_signal or ir.zero
    -- ConstantCombinatorBlueprintControlBehavior.sections is a LogisticSections: {sections = {...}}
    op.cb.sections = {sections = {{
        index = 1,
        filters = {{
            index = 1,
            type = signal.type or 'virtual',
            name = signal.name,
            quality = signal.quality or 'normal',
            comparator = '=',
            count = op.cb.value,
        }},
    }}}
end

--- @param op table
local function finalize_cb(op)
    if op.kind == 'constant' then
        emit_constant(op)
    elseif op.cb.output_signal then
        op.cb.output_signal = op.shape == 'vector' and ir.each or (op.out_signal or ir.zero)
    elseif op.cb.outputs then
        for _, list in ipairs({op.cb.outputs, op.cb.else_outputs}) do
            for _, out in ipairs(list) do
                if op.own[out] then
                    out.signal = op.out_signal or ir.zero
                end
            end
        end
    end
end

--- Minimum spanning tree (Prim) over the endpoints of one net.
--- @param endpoints {op: table, id: integer}[]
--- @param limit number
--- @param wires table[] receives {op_a, id_a, op_b, id_b}
local function connect(endpoints, limit, wires)
    local count = #endpoints
    if count < 2 then
        return
    end

    local function distance(a, b)
        if a.op == b.op then
            -- a combinator cannot be wired to itself; it is joined to the net through the other members
            return math.huge
        end
        local dx, dy = a.op.position.x - b.op.position.x, a.op.position.y - b.op.position.y
        return math.sqrt(dx * dx + dy * dy)
    end

    local in_tree = {[1] = true}
    local best, from = {}, {}
    for i = 2, count do
        best[i] = distance(endpoints[1], endpoints[i])
        from[i] = 1
    end

    for _ = 2, count do
        local pick
        for i = 2, count do
            if not in_tree[i] and (not pick or best[i] < best[pick]) then
                pick = i
            end
        end
        local a, b = endpoints[from[pick]], endpoints[pick]
        if best[pick] == math.huge then
            in_tree[pick] = true
            goto continue
        end
        if best[pick] > limit then
            error({
                message = ('Combinators are %.1f tiles apart but a circuit wire reaches %d'):format(best[pick], limit),
                pos = b.op.pos,
            })
        end
        wires[#wires + 1] = {a.op, a.id, b.op, b.id}
        in_tree[pick] = true
        for i = 2, count do
            if not in_tree[i] then
                local d = distance(endpoints[pick], endpoints[i])
                if d < best[i] then
                    best[i] = d
                    from[i] = pick
                end
            end
        end
        ::continue::
    end
end

--- @param ctx table
--- @return CompilerBlueprint
function emit.build(ctx)
    local ops = ctx.ops

    -- layout: one column per depth; an op sits on the row of its producers so wires stay short
    local columns = {}
    for _, op in ipairs(ops) do
        columns[op.depth] = columns[op.depth] or {}
        table.insert(columns[op.depth], op)
    end
    local depths = {}
    for depth in pairs(columns) do
        depths[#depths + 1] = depth
    end
    table.sort(depths)
    local next_free_row = 0
    for _, depth in ipairs(depths) do
        local column = columns[depth]
        for _, op in ipairs(column) do
            local sum, count = 0, 0
            for _, read in ipairs(op.reads) do
                if read.operand.source == 'op' and read.operand.op.row then
                    sum = sum + read.operand.op.row
                    count = count + 1
                end
            end
            op.desired_row = count > 0 and sum / count or nil
        end
        table.sort(column, function(a, b)
            local ra, rb = a.desired_row or math.huge, b.desired_row or math.huge
            if ra ~= rb then return ra < rb end
            return a.id < b.id
        end)
        local taken = {}
        for _, op in ipairs(column) do
            local row
            if op.desired_row then
                local want = math.floor(op.desired_row + 0.5)
                for delta = 0, #column + 1 do
                    if not taken[want - delta] then row = want - delta break end
                    if not taken[want + delta] then row = want + delta break end
                end
            else
                row = next_free_row
                while taken[row] do row = row + 1 end
                next_free_row = row + 1
            end
            taken[row] = true
            op.row = row
            local tx, ty = op.depth * COLUMN_WIDTH, row * ROW_HEIGHT
            if op.kind == 'constant' then
                op.position = {x = tx + 0.5, y = ty + 0.5}
            else
                op.position = {x = tx + 1, y = ty + 0.5}
            end
            finalize_cb(op)
        end
        next_free_row = 0
    end

    -- nets
    local ext = {red = {}, green = {}}
    local bus = {red = {}, green = {}}
    --- @type table<string, {op: table, id: integer}[]>
    local dedicated = {}
    local bus_used = {red = false, green = false}

    local function dedicated_net(producer, color)
        local key = producer.id .. color
        local net = dedicated[key]
        if not net then
            net = {}
            for _, member in ipairs(producer.group and producer.group.members or {producer}) do
                net[#net + 1] = {op = member, id = connector(member, color, 'output')}
            end
            dedicated[key] = net
        end
        return net
    end

    for _, op in ipairs(ops) do
        for color, slot in pairs(op.slots) do
            local endpoint = {op = op, id = connector(op, color, 'input')}
            if slot.kind == 'ext' then
                table.insert(ext[color], endpoint)
            elseif slot.kind == 'bus' then
                table.insert(bus[color], endpoint)
                bus_used[color] = true
            else
                table.insert(dedicated_net(slot.src, color), endpoint)
            end
        end
    end

    for _, op in ipairs(ops) do
        if op.placement == 'bus' then
            for _, color in ipairs({'red', 'green'}) do
                if bus_used[color] then
                    table.insert(bus[color], {op = op, id = connector(op, color, 'output')})
                end
            end
        end
    end

    -- entities
    --- @type BlueprintEntity[]
    local entities = {}
    local max_distance = math.huge
    for _, op in ipairs(ops) do
        local kind = op_kinds.get(op.kind)
        local name = prototype_name(ctx, kind.combinator)
        max_distance = math.min(max_distance, max_wire_distance(name))
        local entity = {
            entity_number = op.id,
            name = name,
            position = op.position,
            control_behavior = kind.emit(op),
        }
        if op.kind ~= 'constant' then
            entity.direction = defines.direction.east
        end
        entities[op.id] = entity
    end

    -- wires
    local wires = {}
    for _, color in ipairs({'red', 'green'}) do
        connect(ext[color], max_distance, wires)
        connect(bus[color], max_distance, wires)
    end
    for _, net in pairs(dedicated) do
        connect(net, max_distance, wires)
    end
    -- a split root: join the outputs of all members so that any one output port carries the whole result
    if ctx.root.group then
        for _, color in ipairs({'red', 'green'}) do
            local net = {}
            for _, member in ipairs(ctx.root.group.members) do
                net[#net + 1] = {op = member, id = connector(member, color, 'output')}
            end
            connect(net, max_distance, wires)
        end
    end
    table.sort(wires, function(a, b)
        if a[1].id ~= b[1].id then return a[1].id < b[1].id end
        if a[2] ~= b[2] then return a[2] < b[2] end
        if a[3].id ~= b[3].id then return a[3].id < b[3].id end
        return a[4] < b[4]
    end)
    for _, wire in ipairs(wires) do
        local entity = entities[wire[1].id]
        entity.wires = entity.wires or {}
        table.insert(entity.wires, {wire[1].id, wire[2], wire[3].id, wire[4]})
    end

    -- ports
    --- @type CompilerBlueprintPort[]
    local inputs = {}
    for _, color in ipairs({'red', 'green'}) do
        for _, endpoint in ipairs(ext[color]) do
            inputs[#inputs + 1] = {entity_number = endpoint.op.id, wire_connector_id = endpoint.id, color = color}
        end
    end
    --- @type CompilerBlueprintPort[]
    local outputs = {}
    for _, color in ipairs({'red', 'green'}) do
        for _, member in ipairs(ctx.root.group and ctx.root.group.members or {ctx.root}) do
            outputs[#outputs + 1] = {
                entity_number = member.id,
                wire_connector_id = connector(member, color, 'output'),
                color = color,
            }
        end
    end

    return {
        entities = entities,
        inputs = inputs,
        outputs = outputs,
        latency = ctx.root.depth,
    }
end

return emit
