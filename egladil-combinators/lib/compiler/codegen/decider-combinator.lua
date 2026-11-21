
local utils = require('lib.compiler.utils')
local boolean_normalization = require('lib.compiler.optimizer.boolean-normalization')
local unary_reduction = require('lib.compiler.optimizer.unary-reduction')
local default_visitor = require('lib.compiler.visitor')

--- @type SignalID
local default_signal = {type = 'virtual', name = 'signal-0'}
--- @type CircuitNetworkSelection
local no_circuit_network = {red = false, green = false}

--- @param ast CompilerAstNode
--- @param options CompilerDeciderCombinatorCodegenOptions?
--- @return CompilerDeciderCombinatorControlBehavior
local function compile(ast, options)
    local unrealized_signal_count = 0
    --- @type table<string, CompilerUnrealizedSignal>
    local unrealized_signals_by_name = {}
    --- @type table<CompilerAstNode, SignalID>
    local unrealized_signals_by_node = {}

    --- @param node CompilerAstNode
    local function new_unrealized_signal(node)
        local signal = unrealized_signals_by_node[node]
        if signal then
            return signal
        end

        local name = tostring(unrealized_signal_count)
        unrealized_signal_count = unrealized_signal_count + 1

        signal = {
            type = 'unrealized', --[[@diagnostic disable-line]]
            name = name,
        }

        unrealized_signals_by_name[name] = {name = name, node = node}
        unrealized_signals_by_node[node] = signal

        return signal
    end

    --- @type table<DeciderCombinatorOutput, true>
    local explicit_outputs = {}
    --- @type table<DeciderCombinatorOutput, SignalID>
    local rename_targets = {}

    --- @type DeciderCombinatorOutput[]
    local outputs = {}
    --- @type DeciderCombinatorOutput[]
    local else_outputs = {}
    if ast.kind == 'conditional' then
        --- @type DeciderCombinatorOutput?
        local current

        --- @param value integer|string
        local function set_current_value(value)
            current = {
                signal = {type = 'virtual', name = 'signal-0'},
                copy_count_from_input = false,
                constant = value,
            }
        end

        --- @param signal SignalID
        local function set_current_signal(signal)
            current = {
                signal = signal,
                copy_count_from_input = true,
            }
        end

        --- @param intrinsic 'red'|'green'|'input'
        local function set_current_signal_networks(intrinsic)
            current.networks = {
                red = intrinsic ~= 'green',
                green = intrinsic ~= 'red',
            }
        end

        local visitor = table.deep_copy(default_visitor)

        function visitor.visit_integer(self, node) --[[@diagnostic disable-line]]
            set_current_value(node.value)
            return node
        end

        function visitor.visit_boolean(self, node) --[[@diagnostic disable-line]]
            set_current_value(node.value and 1 or 0)
            return node
        end

        function visitor.visit_identifier(self, node) --[[@diagnostic disable-line]]
            set_current_signal(new_unrealized_signal(node))
            return node
        end

        function visitor.visit_signal(self, node) --[[@diagnostic disable-line]]
            set_current_signal(node.signal)
            return node
        end

        function visitor.visit_tag(self, node) --[[@diagnostic disable-line]]
            set_current_signal(new_unrealized_signal(node))
            return node
        end

        function visitor.visit_call(self, node) --[[@diagnostic disable-line]]
            set_current_signal(new_unrealized_signal(node))
            return node
        end

        local default_visit_intrinsic = visitor.visit_intrinsic
        function visitor.visit_intrinsic(self, node) --[[@diagnostic disable-line]]
            local name = node.name
            if name == 'red' or name == 'green' or name == 'input' then
                node = default_visit_intrinsic(self, node) --[[@as CompilerAstNodeIntrinsic]]
                set_current_signal_networks(name) --[[@diagnostic disable-line]]
            elseif name == 'output' then
                local signal_arg = node.arguments[1]
                local value_arg = node.arguments[2]
                self:visit(signal_arg)
                local signal = current
                assert(signal)
                --- @type DeciderCombinatorOutput?
                current = nil
                self:visit(value_arg)
                if current.constant ~= nil then
                    current.signal = signal.signal
                    explicit_outputs[current] = true
                else
                    -- A decider cannot rename a copied signal. The caller has to rename it to the target.
                    rename_targets[current] = signal.signal
                end
            else
                set_current_signal(new_unrealized_signal(node))
            end
            return node
        end

        function visitor.visit_unary(self, node) --[[@diagnostic disable-line]]
            set_current_signal(new_unrealized_signal(node))
            return node
        end

        function visitor.visit_binary(self, node) --[[@diagnostic disable-line]]
            set_current_signal(new_unrealized_signal(node))
            return node
        end

        function visitor.visit_conditional(self, node) --[[@diagnostic disable-line]]
            set_current_signal(new_unrealized_signal(node))
            return node
        end

        visitor:visit(ast.then_branch)
        if current then
            table.insert(outputs, current)
            --- @type DeciderCombinatorOutput?
            current = nil
        end

        visitor:visit(ast.else_branch)
        if current then
            if utils.two_point_one then
                if current.constant ~= 0 then
                    table.insert(else_outputs, current)
                end
            elseif current.constant ~= 0 then
                error({message = 'Factorio 2.1 is required for ?: else branches with a non-zero value.', pos = ast.else_branch.pos.extended})
            end
            --- @type DeciderCombinatorOutput?
            current = nil
        end

        ast = ast.condition
    end

    if ast.type ~= 'boolean' then
        error({message = 'Only boolean expressions and conditional operators can be compiled to a decider combinator', pos = ast.pos.extended})
    end

    --- @type DeciderCombinatorCondition[]
    local conditions = {}
    do
        --- @type DeciderCombinatorCondition?
        local current = nil
        --- @type ('left'|'right')?
        local side = nil

        --- @param signal SignalID
        local function set_current_signal(signal)
            if side == 'left' then
                current.first_signal = signal
            elseif side == 'right' then
                current.second_signal = signal
            else
                assert(false)
            end
        end

        --- @param intrinsic 'red'|'green'|'input'
        local function set_current_signal_networks(intrinsic)
            --- @type CircuitNetworkSelection?
            local networks = {
                red = intrinsic ~= 'green',
                green = intrinsic ~= 'red',
            }
            if side == 'left' then
                current.first_signal_networks = networks
            elseif side == 'right' then
                current.second_signal_networks = networks
            else
                assert(false)
            end
        end

        --- @param compare_type 'and'|'or'
        local function insert_current(compare_type)
            if not current then
                return false
            end

            current.compare_type = compare_type
            table.insert(conditions, current)
            current = nil

            return true
        end

        local visitor = table.deep_copy(default_visitor)

        function visitor.visit_integer(self, node) --[[@diagnostic disable-line]]
            assert(side == 'right')
            current.constant = node.value
            return node
        end

        function visitor.visit_boolean(self, node) --[[@diagnostic disable-line]]
            current = {
                first_signal = default_signal,
                first_signal_networks = no_circuit_network,
                second_signal = default_signal,
                second_signal_networks = no_circuit_network,
                comparator = (node.value and '=' or '!='),
            }

            return node
        end

        function visitor.visit_identifier(self, node) --[[@diagnostic disable-line]]
            set_current_signal(new_unrealized_signal(node))
            return node
        end

        function visitor.visit_signal(self, node) --[[@diagnostic disable-line]]
            set_current_signal(node.signal)
            return node
        end

        function visitor.visit_tag(self, node) --[[@diagnostic disable-line]]
            set_current_signal(new_unrealized_signal(node))
            return node
        end

        function visitor.visit_call(self, node) --[[@diagnostic disable-line]]
            set_current_signal(new_unrealized_signal(node))
            return node
        end

        local default_visit_intrinsic = visitor.visit_intrinsic
        function visitor.visit_intrinsic(self, node) --[[@diagnostic disable-line]]
            local name = node.name
            if name == 'red' or name == 'green' or name == 'input' then
                node = default_visit_intrinsic(self, node) --[[@as CompilerAstNodeIntrinsic]]
                set_current_signal_networks(name) --[[@diagnostic disable-line]]
            else
                set_current_signal(new_unrealized_signal(node))
            end
            return node
        end

        function visitor.visit_unary(self, node) --[[@diagnostic disable-line]]
            set_current_signal(new_unrealized_signal(node))
            return node
        end

        function visitor.visit_binary(self, node) --[[@diagnostic disable-line]]
            local comparator = utils.decider_combinator_op[node.op]
            if comparator then
                current = {comparator = comparator}
                local old_side = side
                side = 'left'
                self:visit(node.left)
                side = 'right'
                self:visit(node.right)
                side = old_side
            elseif node.op == '&&' then
                local ands = utils.flatten_operators(node, '&&')
                local first = true
                for _, sub in pairs(ands) do
                    self:visit(sub.node)
                    if insert_current(first and 'or' or 'and') then
                        first = false
                    end
                end
            elseif node.op == '||' then
                local ors = utils.flatten_operators(node, '||')
                for _, sub in pairs(ors) do
                    self:visit(sub.node)
                    insert_current('or')
                end
            else
                set_current_signal(new_unrealized_signal(node))
            end

            return node
        end

        function visitor.visit_conditional(self, node) --[[@diagnostic disable-line]]
            set_current_signal(new_unrealized_signal(node))
            return node
        end

        visitor:visit(ast)
        insert_current('or')
    end

    --- @type CompilerDeciderCombinatorControlBehavior
    return {
        conditions = conditions,
        outputs = outputs,
        else_outputs = else_outputs,
        signals = unrealized_signals_by_name,
        explicit_outputs = explicit_outputs,
        rename_targets = rename_targets,
    }
end

return compile
