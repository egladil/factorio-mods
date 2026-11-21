
--- @class CompilerSimplePosition
--- @field start integer
--- @field finish integer

--- @class CompilerPosition
--- @field main CompilerSimplePosition
--- @field inclusive CompilerSimplePosition
--- @field extended CompilerSimplePosition

--- @class CompilerError
--- @field message string
--- @field pos CompilerSimplePosition|integer

--- @alias CompilerTokenKind 'tag'|'integer'|'identifier'|'symbol'|'eof'
--- @alias CompilerTokenValue string|{name: string, payload: string?, value: string}

--- @class CompilerTokenString
--- @field kind '"integer"'|'"identifier"'|'"symbol"'|'"eof"'
--- @field value string
--- @field pos integer

--- @class CompilerTokenTag
--- @field kind '"tag"'
--- @field value CompilerTokenValue
--- @field pos integer

--- @alias CompilerToken CompilerTokenString|CompilerTokenTag

--- @alias CompilerUnaryOperator '+'|'-'|'!'|'~'
--- @alias CompilerBooleanOperator '&&'|'||'
--- @alias CompilerBitwiseOperator '&'|'^'|'|'|'<<'|'>>'
--- @alias CompilerComparisonOperator '=='|'!='|'<'|'<='|'>'|'>='
--- @alias CompilerArithmeticOperator '+'|'-'|'*'|'/'|'%'
--- @alias CompilerBinaryOperator CompilerBooleanOperator|CompilerBitwiseOperator|CompilerComparisonOperator|CompilerArithmeticOperator

--- @alias CompilerIntrinsic 'red'|'green'|'input'|'output'|'pow'|'sum'|'prod'|'and'|'or'|'xor'

--- @alias CompilerNodeKind 'integer'|'identifier'|'tag'|'call'|'unary'|'binary'|'conditional'|'boolean'|'signal'|'intrinsic'

-- Parser nodes

--- @class CompilerAstNodeInteger
--- @field kind '"integer"'
--- @field type '"number"'
--- @field const `true`
--- @field value integer
--- @field pos CompilerPosition

--- @class CompilerAstNodeIdentifier
--- @field kind '"identifier"'
--- @field type nil
--- @field name string
--- @field pos CompilerPosition

--- @class CompilerAstNodeTag
--- @field kind '"tag"'
--- @field type nil
--- @field name string
--- @field value string?
--- @field quality string?
--- @field pos CompilerPosition

--- @class CompilerAstNodeCall
--- @field kind '"call"'
--- @field type '"boolean"'|'"number"'|nil
--- @field name string
--- @field arguments CompilerAstNode[]
--- @field pos CompilerPosition

--- @class CompilerAstNodeUnary
--- @field kind '"unary"'
--- @field type '"boolean"'|'"number"'
--- @field op CompilerUnaryOperator
--- @field operand CompilerAstNode
--- @field pos CompilerPosition

--- @class CompilerAstNodeBinary
--- @field kind '"binary"'
--- @field type '"boolean"'|'"number"'
--- @field op CompilerBinaryOperator
--- @field left CompilerAstNode
--- @field right CompilerAstNode
--- @field pos CompilerPosition

--- @class CompilerAstNodeConditional
--- @field kind '"conditional"'
--- @field type '"boolean"'|'"number"'|nil
--- @field condition CompilerAstNode
--- @field then_branch CompilerAstNode
--- @field else_branch CompilerAstNode
--- @field pos CompilerPosition

-- Resolver nodes

--- @class CompilerAstNodeBoolean
--- @field kind '"boolean"'
--- @field type '"boolean"'
--- @field const `true`
--- @field value boolean
--- @field pos CompilerPosition

--- @class CompilerAstNodeSignal
--- @field kind '"signal"'
--- @field type '"signal"'
--- @field signal SignalID
--- @field pos CompilerPosition

--- @class CompilerAstNodeIntrinsic
--- @field kind '"intrinsic"'
--- @field type '"boolean"'|'"number"'|'"signal"'
--- @field name CompilerIntrinsic
--- @field arguments CompilerAstNode[]
--- @field pos CompilerPosition

--- @alias CompilerAstNode CompilerAstNodeInteger|CompilerAstNodeIdentifier|CompilerAstNodeTag|CompilerAstNodeCall|CompilerAstNodeIntrinsic|CompilerAstNodeUnary|CompilerAstNodeBinary|CompilerAstNodeConditional|CompilerAstNodeBoolean|CompilerAstNodeSignal

--- @class CompilerAstVisitor
--- @field visit_integer fun(self: CompilerAstVisitor, node: CompilerAstNodeInteger): CompilerAstNode
--- @field visit_boolean fun(self: CompilerAstVisitor, node: CompilerAstNodeBoolean): CompilerAstNode
--- @field visit_signal fun(self: CompilerAstVisitor, node: CompilerAstNodeSignal): CompilerAstNode
--- @field visit_identifier fun(self: CompilerAstVisitor, node: CompilerAstNodeIdentifier): CompilerAstNode
--- @field visit_tag fun(self: CompilerAstVisitor, node: CompilerAstNodeTag): CompilerAstNode
--- @field visit_call fun(self: CompilerAstVisitor, node: CompilerAstNodeCall): CompilerAstNode
--- @field visit_intrinsic fun(self: CompilerAstVisitor, node: CompilerAstNodeIntrinsic): CompilerAstNode
--- @field visit_unary fun(self: CompilerAstVisitor, node: CompilerAstNodeUnary): CompilerAstNode
--- @field visit_binary fun(self: CompilerAstVisitor, node: CompilerAstNodeBinary): CompilerAstNode
--- @field visit_conditional fun(self: CompilerAstVisitor, node: CompilerAstNodeConditional): CompilerAstNode
--- @field visit fun(self: CompilerAstVisitor, node: CompilerAstNode): CompilerAstNode
--- @field visit_all fun(self: CompilerAstVisitor, nodes: CompilerAstNode[]): CompilerAstNode[]

-- Code generation

--- @class CompilerUnrealizedSignal
--- @field name string
--- @field node CompilerAstNode

--- @class CompilerNodeWithOperator
--- @field op CompilerBinaryOperator
--- @field node CompilerAstNode

--- @class CompilerCombinatorTypes
--- @field arithmetic_combinator (string|LuaEntityPrototype)?
--- @field constant_combinator (string|LuaEntityPrototype)?
--- @field decider_combinator (string|LuaEntityPrototype)?
--- @field selector_combinator (string|LuaEntityPrototype)?

--- @class CompilerDeciderCombinatorControlBehavior
--- @field conditions DeciderCombinatorCondition[]
--- @field outputs DeciderCombinatorOutput[]
--- @field else_outputs DeciderCombinatorOutput[]
--- @field signals table<string, CompilerUnrealizedSignal>
--- @field explicit_outputs table<DeciderCombinatorOutput, true> outputs whose signal was chosen by the user (`output(sig, constant)`)
--- @field rename_targets table<DeciderCombinatorOutput, SignalID> copy outputs that `output(sig, value)` wants renamed to `sig`

--- @class CompilerDeciderCombinatorCodegenOptions

--- @class CompilerBlueprintPort
--- @field entity_number uint32
--- @field wire_connector_id defines.wire_connector_id
--- @field color 'red'|'green'

--- @class CompilerBlueprint
--- @field entities BlueprintEntity[] wires live on BlueprintEntity.wires
--- @field inputs CompilerBlueprintPort[] connect the external red/green input to any of these (per color)
--- @field outputs CompilerBlueprintPort[] the result appears here
--- @field latency integer ticks from input to output
--- @field temporary_count integer distinct temporary signals used
--- @field stats {bus_values: integer, delay_steps: integer, tapped_delays: integer}

--- @class CompilerBlueprintCodegenOptions
--- @field combinators CompilerCombinatorTypes? default vanilla prototype names
--- @field temporary_signals SignalID[]? overrides the pool of temporary signals (tests)

--- @class CompilerBlueprintOpKind
--- @field combinator 'arithmetic_combinator'|'decider_combinator'|'selector_combinator'|'constant_combinator'
--- @field input_model 'per_operand'|'whole_input'|'none'
--- @field shape fun(op: table): 'scalar'|'vector'
--- @field emit fun(op: table): table control_behavior for the BlueprintEntity
--- @field fixed_output SignalID? set when the combinator cannot choose its output signal
