// DParser grammar. The start rule is expression.
// Operator precedence is encoded by the grammar levels, from weakest
// (conditional) to strongest (unary).

expression: conditional;

conditional:
    logical_or
  | logical_or '?' expression ':' conditional $right 2
  ;

logical_or:
    logical_or '||' logical_and $left 3
  | logical_and
  ;

logical_and:
    logical_and '&&' bitwise_or $left 4
  | bitwise_or
  ;

bitwise_or:
    bitwise_or '|' bitwise_xor $left 5
  | bitwise_xor
  ;

bitwise_xor:
    bitwise_xor '^' bitwise_and $left 6
  | bitwise_and
  ;

bitwise_and:
    bitwise_and '&' equality $left 7
  | equality
  ;

equality:
    equality '==' relational $left 8
  | equality '!=' relational $left 8
  | relational
  ;

relational:
    relational '<' shift $left 9
  | relational '<=' shift $left 9
  | relational '>' shift $left 9
  | relational '>=' shift $left 9
  | shift
  ;

shift:
    shift '<<' additive $left 10
  | shift '>>' additive $left 10
  | additive
  ;

additive:
    additive '+' multiplicative $left 11
  | additive '-' multiplicative $left 11
  | multiplicative
  ;

multiplicative:
    multiplicative '*' unary $left 12
  | multiplicative '/' unary $left 12
  | multiplicative '%' unary $left 12
  | unary
  ;

unary:
    '+' unary $right 13
  | '-' unary $right 13
  | '!' unary $right 13
  | '~' unary $right 13
  | primary
  ;

primary:
    integer
  | rich_text_tag
  | function_call
  | identifier
  | '(' expression ')'
  ;

function_call:
    identifier '(' argument_list? ')'
  ;

argument_list:
    expression (',' expression)*
  ;

integer:
    "0[xX][0-9a-fA-F]+"
  | "0[bB][01]+"
  | "[0-9]+"
  ;

identifier:
    "[a-zA-Z_][a-zA-Z_0-9]*"
  | '\'' escaped_identifier '\''
  ;

escaped_identifier:
    "[^']*"
  ;

// Accepts both [tag-name] and [tag-name=payload].
// This covers ordinary value tags (e.g. [item=iron-plate]), valueless
// tags (e.g. [space-age]), and modifier tags such as [color=...] and
// [font=...]. The payload is kept intact here because commas may be
// part of it.
rich_text_tag:
    '[' tag_name ']'
  | '[' tag_name '=' tag_payload ']'
  ;

tag_name:
    "[a-zA-Z][a-zA-Z0-9-]*"
  ;

tag_payload:
    "[^\\]]+"
  ;
