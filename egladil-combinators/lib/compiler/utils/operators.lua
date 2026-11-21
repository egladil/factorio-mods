local utils = {}

--- @type table<CompilerBinaryOperator, ArithmeticCombinatorParameterOperation>
utils.arithmetic_combinator_op = {
    ['*'] = '*',
    ['/'] = '/',
    ['+'] = '+',
    ['-'] = '-',
    ['%'] = '%',
    ['<<'] = '<<',
    ['>>'] = '>>',
    ['&'] = 'AND',
    ['|'] = 'OR',
    ['^'] = 'XOR',
}

--- @type table<CompilerBinaryOperator, ComparatorString>
utils.decider_combinator_op = {
    ['=='] = '=',
    ['>'] = '>',
    ['<'] = '<',
    ['>='] = '≥',
    ['<='] = '≤',
    ['!='] = '≠',
}

--- @type table<ArithmeticCombinatorParameterOperation|ComparatorString, CompilerBinaryOperator>
utils.ast_binary_op = table.deep_merge({
    table.inverted(utils.arithmetic_combinator_op),
    table.inverted(utils.decider_combinator_op),
    {
        ['>='] = '>=',
        ['<='] = '<=',
        ['!='] = '!=',
    },
})

--- @type table<string, CompilerUnaryOperator>
utils.unary_ops = {
    ['+'] = '+',
    ['-'] = '-',
    ['~'] = '~',
    ['!'] = '!',
}

--- @type table<string, CompilerBinaryOperator>
utils.binary_ops = {
    ['&&'] = '&&',
    ['||'] = '||',
    ['&'] = '&',
    ['|'] = '|',
    ['^'] = '^',
    ['<<'] = '<<',
    ['>>'] = '>>',
    ['=='] = '==',
    ['!='] = '!=',
    ['<'] = '<',
    ['>'] = '>',
    ['<='] = '<=',
    ['>='] = '>=',
    ['+'] = '+',
    ['-'] = '-',
    ['*'] = '*',
    ['/'] = '/',
}

return utils
