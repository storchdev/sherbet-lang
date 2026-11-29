# Lexer fixtures

Each case lexes `<case>.sher` and compares a token dump with `<case>.expected`, byte for byte, including the trailing newline.

## Dump format

Tokens are separated by one space. After each `NL` the dump starts a new line. The last token is always `EOF`.

The format is meant to come straight out of `$` procs. Every token kind prints as its spelling (`fn`, `+`, `.[`, `NL`, `EOF`), which a string value on each `TokenKind` member gives for free. Tokens that carry data print as `kind:value`.

| Token | Dump |
|---|---|
| Keyword, operator, punctuation | its spelling |
| `$0` | `$` and the index |
| Name | `id:foo` |
| Whole or fractional number | `int:1000`, `float:1.5`, as kept by the lexer: underscores gone, base prefix and exponent kept |
| Byte | `byte:35`, the numeric value |
| String | `str:"text"`, the final value quoted with Nim's `addQuoted`, so `\n`, `\t`, `\"`, `\'` and `\\` are escaped again and other control bytes print as `\xHH` |
| Interpolated string | `fstr[ "text" { id:x } ]`: the parts separated by spaces. A text part prints quoted like a string. An expression part prints as `{`, its tokens, then ` : ` and its spec parts if it has a spec, then `}`, so `{ id:x : "r3 fill0" }` and `{ id:x : "." { id:p } }`. The `{x=}` form adds `=` after the tokens: `{ id:x = }`. Empty text parts are left out |
| Newline | `NL` |

A case named `err_*` expects exactly what `emitDiagnostics` writes for the first error: the `file:LINE:COL: error: message` header, the source line, and the carets under the span. The lexer stops at the first error for these cases. Messages for errors that are not implemented yet were chosen when the fixtures were written; match them, or change the fixture along with the message.

## Cases

| Case | What it checks |
|---|---|
| empty_file | no tokens but EOF |
| comment_only | a leading newline is not a token |
| no_trailing_newline | no `NL` is invented at end of file |
| blank_lines | newlines collapse, leading ones drop |
| crlf | CRLF is one newline |
| keywords | every keyword |
| identifiers | names that start with a keyword stay names |
| operators | every binary and unary operator |
| compound_assign | every compound assignment |
| longest_match | longest match with no spaces |
| postfix | postfix tokens, and `!=` beats `!` |
| two_word_ops | `not in` and `is not` stay two tokens |
| punctuation | separators |
| shorthand | `$` plus digits is one token |
| numbers | whole and fractional forms, underscores dropped, `1.0` is a float, `e+` |
| number_dots | when a `.` joins a number |
| bytes | byte literals and escapes |
| strings | plain strings, escapes, literal braces |
| raw_strings | raw strings, and `r` alone is still a name |
| triple_strings | first newline and common indent removed |
| interpolation | nested strings and braces; a nested `:` is not a spec |
| format_spec | spec text and nested expressions, including a brace inside a nested string |
| nl_in_brackets | dropped inside `( )`, `[ ]`, `.[ ]` |
| nl_in_braces | kept inside `{ }`, except right after `{` |
| nl_brace_in_paren | only the innermost bracket counts |
| nl_after_operator | line continues after an operator |
| nl_open_range | `..` and `..=` do not continue a line |
| nl_after_postfix | postfix `!` does not continue a line |
| nl_method_chain | leading `.`, past blank and comment lines |
| nl_leading_view | leading `.[` also continues |
| nl_leading_range | leading `..` does not continue |
| nl_leading_pipe | leading `|` continues, `|=` does not |
| comments | comments act like the end of the line |
| err_empty_prefix | base prefix with no digits |
| err_bad_digit | digit outside the base |
| err_unterminated_string | plain string hits a newline |
| err_unterminated_byte | byte literal with no close |
| err_long_byte | a byte literal holds one byte |
| err_unknown_char | character no token starts with |
| optional_arrow | `?` and `->` |
| nl_after_word_op | word operators continue a line |
| format_debug | the `{x=}` form, and `==` is not it |
| err_number_suffix | number runs into a letter |
| err_upper_prefix | base prefixes are lowercase |
| err_empty_exponent | `e` and a sign need digits |
| err_underscore | `_` only between two digits |
| err_leading_zero | no leading zeros on decimals |
| err_stray_hash | `#` never reaches the lexer legally |
| err_lone_dollar | `$` needs digits |
| err_dollar_suffix | `$n` runs into a letter |
| err_dollar_underscore | `_` after `$n` is part of the suffix |
| err_dollar_leading_zero | no leading zeros after `$` |
| err_dollar_too_large | the index must fit in an `int` |
| shorthand_fields | `$0.0` is a tuple access, not a fraction |
| shorthand_interp | `$n` inside an interpolated string |
| directive_block | test data is skipped, even `"""` and `//` |
| directive_in_string | a directive inside `"""` is text |
| directive_unclosed | a directive still counts inside an open bracket |
| pragma_line | a pragma line makes no tokens |
| nl_leading_else | leading `else` and `catch` continue, as whole words |
| nl_after_colon | a body can start on the line after `:` |
| escapes | remaining escapes |
| err_bad_escape | unknown escape |
| err_bad_hex_escape | `\x` needs two hex digits |

## Not covered yet

- The contents of stored test blocks and pragmas. The dump only shows that they produce no tokens.
- Spans other than the error positions, and the line-break flag on each token.
