[(comment) (block_comment)] @comment
(note) @attribute
[(string) (heredoc_body)] @string
[(integer) (float)] @number
(boolean) @boolean
[(null) (uninitialized)] @constant.builtin
[(compiler_directive) "#string"] @keyword.directive
["if" "ifx" "then" "else" "while" "for" "case" "return" "break" "continue"
 "remove" "defer" "push_context" "using" "struct" "union" "enum" "enum_flags"
 "cast" "xx" "inline" "no_inline" "operator" "interface"] @keyword

(procedure_declaration name: (identifier) @function)
(procedure_declaration name: (operator_name) @function)
(call_expression function: (identifier) @function.call)
(call_expression function: (member_expression member: (identifier) @function.method.call))
(struct_declaration name: (identifier) @type)
(enum_declaration name: (identifier) @type)
(const_declaration name: (identifier) @constant)
(variable_declaration name: (identifier) @variable)
(parameter name: (identifier) @variable.parameter)
(named_return name: (identifier) @variable.parameter)
(types (identifier) @type)
(member_type member: (identifier) @type)
(parameterized_type (identifier) @type)
(polymorphic_type (identifier) @type)
(struct_literal type: (identifier) @type)
(array_literal type: (identifier) @type)
(field_initializer name: (identifier) @variable.member)
(tagged_union_binding tag: (member_expression member: (identifier) @constant))
(postfix_dereference) @operator
["+" "-" "*" "/" "%" "=" "==" "!=" "===" "<" ">" "<=" ">=" "!" "&&" "||"
 "&" "&~" "|" "^" "~" "<<" ">>" "<<<" ">>>" "->" "=>" ".."
 "+=" "-=" "*=" "/=" "%=" "&=" "|=" "^=" "<<=" ">>=" "<<<=" ">>>=" "&&=" "||="] @operator
["(" ")" "[" "]" "{" "}" ".{" ".["] @punctuation.bracket
["," ",," ";" ":" "::" "."] @punctuation.delimiter
