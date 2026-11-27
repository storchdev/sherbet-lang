# Sherbet Language Spec — Draft v0.2

Nov 8, 2026 · @Hudson Shi

## Goals and principles

Sherbet is a statically typed, compiled language for competitive programming and Advent of Code, built to get from idea to accepted solution with the least friction. It compiles to C and is not meant for large, durable software, though a program can import helper files of its own.

**Goals**

- Fast to write: no required type annotations, little ceremony, short names.
- Fast to run: native machine integers and floats unless the program opts into big or modular numbers.
- Fluent chaining over arrays, maps, strings and ranges.
- Strict compile-time checking after inference, with errors that point at the cause.
- Built-in input reading, grid, graph and matrix helpers for the problems it is made for.
- Judge-ready output: `sherbet emit --standalone` prints one self-contained C file that can be submitted to a Linux judge that accepts C.

**Non-goals**

- Packages, package managers or project manifests. A file can import other files, and that is all.
- Class hierarchies and inheritance.
- Manual memory management.
- User-written generic syntax such as `<T>` or trait bounds.
- Platforms other than Linux, for now. This rules out Windows judges, including Codeforces.

**Principles**

1. Writability above maintainability.
2. Python's feel for numbers, with static types and native speed.
3. One naming scheme per feature family: every input function starts with `read_`.
4. Avoid JavaScript's traps: no implicit string coercion, no lexicographic default sort, no truthiness surprises.
5. Keep the compiler small: write as much of the library as possible in the language itself.

## Syntax basics

Braces delimit blocks, and newlines or optional semicolons end statements. A braced block is an expression whose value is its last expression, everywhere: function and lambda bodies, `if`, `match` and `try`. `return` is for leaving a function early. A program is a file of top-level statements and functions, run in order, with no `main`. It can import other files; see Imports.

```
// assignment declares a variable the first time; types are inferred
n = read_int()
total = 0
for i in 0..n { total += i * i }

// one function form: `=` and an expression, which may be a block
fn sq(x) = x * x
fn index_of(arr, t) = {   // a block's value is its last expression
  for i in 0..arr.len() {
    if arr[i] == t { return i }   // return leaves the function early
  }
  null                    // so index_of returns int?
}

f = (a, b) => a + b
label = if total > 9 { "big" } else { "small" }
a, b = b, a + b           // parallel assignment
if 0 <= r < n { ... }     // chained comparison
outer: for r in 0..n {    // labeled loop
  for c in 0..m { if g[r][c] == 'S' { break outer } }
}
```

- **Semicolons and line breaks.** `;` ends a statement anywhere a newline would, so one-liners work: `for i in 0..n { s += a[i]; t ^= a[i] }` and `fn f(x) = { y = x * 2; y + 1 }`. A trailing `;` is allowed and changes nothing, so `{ print(x); 0; }` still yields `0`. A statement that starts with `if`, `for`, `while`, `match`, `try` or `fn` and ends with its closing `}` needs no `;` before the next statement on the same line: `for x in a { s += x } print(s)`. Any other statement, such as an assignment whose value is an `if`, still needs one. A newline does not end a statement inside `( )` or `[ ]`, after a binary operator other than `..` and `..=`, after `=`, `=>`, `:` or comma, or before a line that starts with `.`, `?.`, `|`, `else` or `catch`, so chains and long expressions can be broken across lines.
- **Trailing separators.** Every comma-separated list allows a trailing comma: array, map and set literals, tuples, call arguments, parameter lists, record and variant fields, patterns, type syntax and import selectors such as `import geom.{dist, Point,}`. This makes one-item-per-line lists easy to reorder. A trailing comma never changes meaning, and there are no one-element tuples, so `(x,)` is a compile error rather than Python's 1-tuple. `match` arms separated by `;` allow a trailing `;` too, and a variant list may start with `|`.
- **Bindings:** `x = expr` declares `x` the first time and reassigns it afterwards. Assigning to a name that exists in an enclosing scope of the same function, including one captured by a lambda, reassigns it; otherwise it declares a new local. `let x = expr` is optional and always creates a new binding in the current scope, which is how to shadow. Destructuring needs no parentheses: `a, b = b, a + b` evaluates the right side first. The compiler warns about a variable that is assigned but never read, which catches typos. There is no `const`.
- **Compound assignment** exists for every arithmetic and bit operator: `+= -= *= /= ~/= %= **= @= &= |= ^= <<= >>=`. `x op= e` evaluates `x`'s target once and follows the same rules as `x = x op e`, so `flag &= ok` works on a `bool` and `mask <<= 1` traps like any other shift.
- **`=` and `:`.** `=` gives a name its value: assignments, `fn` and `type` definitions, parameter defaults and `#default`. `:` labels something without creating or changing a variable: type annotations, map entries, named arguments and fields, match arms and loop labels. So `fn f(k: int = 1)` declares a type and a default, and `f(k: 2)` names an argument.
- **Control flow:** `if`/`else`, `match` and `try`/`catch` are expressions; `while`, `for x in iterable`, `break` and `continue` are statements. `for` takes a pattern, and a top-level comma adds an index; see Loop forms. Each iteration gets a fresh loop variable, so a closure made inside the loop keeps that iteration's value, not the last one.
- **Loop forms.** A top-level comma adds an index counted from 0, and parentheses destructure the element:
  ```
  for x in arr
  for i, x in arr            // index, element
  for (u, v) in edges        // destructure the element
  for i, (u, v) in edges     // both
  for k, v in m              // key, value
  for i, k, v in m           // index, key, value
  for k, (a, b) in m         // patterns work in any position
  ```
  - `for u, v in edges` over tuple elements is a compile error with a hint to write `for (u, v)` or `for i, (u, v)`, since the index reading would silently compile in code like `adj[u].push(v)`. To keep a whole tuple beside its index, use `for (i, p) in points.enumerate()`.
  - A map loop takes exactly two or three top-level names. `for x in m` and `for (k, v) in m` are compile errors whose hint lists `for k, v in m`, `m.keys()` and `m.values()`.
  - Three top-level names work only on maps.
- **Labeled loops:** `outer: for ...` names a loop, and `break outer` or `continue outer` acts on it from any depth.
- **Boolean operators are words:** `and`, `or` and `not`, as in Python, with `not in` and `is not` as the negated forms. `not` binds looser than comparisons, so `not x == y` and `not a in b` need no parentheses. There is no `&&`, `||` or prefix `!`; writing one is a compile error with a hint, and `!x` points to `~x` or `not x`. `!` appears only in `!=` and in `x!`, which unwraps an optional (see Errors and optionals).
- **`~ & | ^` follow the operand type.** On integers they are bitwise. On `bool`, `~x` is a tight negation of one value, so `~a and b` is `(not a) and b`, and `& | ^` are logical and, or and xor. `not` negates everything up to the next `and` or `or`. `&` and `|` always evaluate both sides, so a guard such as `i < n and a[i]` must use `and`. Mixing `bool` with an integer, or shifting a `bool`, is a compile error.
- **Chained comparisons:** `0 <= r < n` means `0 <= r and r < n`, with `r` evaluated once.
- **Ranges:** `a..b` excludes `b`, `a..=b` includes it, and both are lazy. `a..` has no end, so `for t in 1.. { ... }` loops until `break`. Slices may leave out either end: `a[i..]`, `a[..j]`. `..` binds looser than arithmetic and bit operators, so `a..b+1` is `a..(b+1)` and `0..1<<n` loops over every bitmask.
- **Operator precedence,** lowest first:

  | Operators | Notes |
  | --- | --- |
  | `or` | Logical or, or an optional's default |
  | `and` | |
  | `not` | Prefix |
  | `== != < > <= >= in` `not in` `is` `is not` | Chained, except `is` and `is not` |
  | `.. ..=` | Non-associative; either end may be missing |
  | `\|` | |
  | `^` | |
  | `&` | |
  | `<< >>` | Left-associative |
  | `+ -` | Left-associative |
  | `* / ~/ % @ \` | Left-associative |
  | unary `- ~` | Prefix |
  | `**` | Right-associative; `-2**2` is `-4`, and the exponent may be negated, as in `x ** -1` |
  | `. () [] .[] ! ?.` | Postfix |

  Bare `try expr` and `raise expr` take everything tighter than `or` as their operand.
- **Blocks are expressions.** `{ ... }` runs its statements, and its value is its last expression. A block that ends in a statement, such as a `for` loop or an assignment, has no value (unit, which is not `null`, so `x = print(1)` is an error). The rule is the same for function bodies, lambda bodies, `if`, `match` and `try`.
- **Functions** are `fn name(args) = expr`, and a longer body is a block: `fn f(x) = { ... }`. There is no second form; `fn f(x) { ... }` without the `=` is an error with a hint. Lambdas, `(args) => expr`, follow the same rule; see Closures.
- **Where `{` starts a block.** After `fn ... =`, after `=>`, after a match arm's colon, and after the head of `if`, `else`, `while`, `for`, `match`, `try` or `catch`, `{` always starts a block. A map literal in one of those places needs parentheses: `fn empty() = ({})`. Outside such a head, a `{` on the same line after a call's `)` or a `.name` is a trailing closure. Anywhere else in an expression, `{` starts a map literal if it is empty or holds `key: value` entries, and a shorthand closure otherwise (see Closures). So there is no bare block as a value: `x = { a + 1 }` is a closure, not a number. In the head of an `if`, `while`, `for` or `match`, the first `{` outside brackets starts the body, so a map literal there needs parentheses: `if k in ({1: 2}) { ... }`.
- **`return`** leaves the function early with a value and has type never, so `x = if ok { 5 } else { return -1 }` type-checks. The return type unifies every `return` with the body's value. A `return` on the last line is allowed but never needed. It is an error if some paths produce a value and others do not. Inside a lambda, `return` exits the lambda only.
- **Top level and scope.** Top-level variables are globals, visible inside every function, so input read at the top can be used by `fn dfs(u)` below it. Functions can be called before the line that defines them. Reading a global before its first assignment, as when a function runs above the line that sets it, traps with kind `"unset"` and names the variable. A `fn` may also be defined inside another function, where it can recurse and captures variables by reference like a lambda.
- **Comments:** `//` to the end of the line.

## Type system

Types are inferred with Hindley-Milner-style unification, so users almost never write them, yet every program is fully checked at compile time before code generation.

- **Implicit generics.** A function with unconstrained parameters is generic: `fn swap(p) = (p.1, p.0)` works for any pair. Each call site gets its own specialized copy (monomorphization), so there is no runtime cost.
- **Template-style operator checks.** Inside a generic body, `a + b` is resolved when the function is instantiated with concrete types. So `fn add(a, b) = a + b` works for ints, floats and strings, and `add([1], 5)` is an error at the call. Mixed `int` and `float` arguments apply the numeric widening rule.
- **Trade-off.** Errors in generic code appear at the call site, and a generic function nobody calls is never fully checked. The library therefore needs a test file that calls every function.
- **Chaining helps inference.** The receiver is checked before the arguments, so in `pts.map(p => p.x)` the element type of `pts` is known when the lambda is checked. A bare `f = p => p.x` that is never used is an error.
- **Empty literals** such as `[]` and `{}` take their type from later use, and it is an error if none is found.
- **Field access is structural.** `fn norm(p) = p.x*p.x + p.y*p.y` works on any tuple or record that has `x` and `y`; the field is checked at instantiation.
- **Optionals.** `T?` is a value or `null`, and whether a slot is optional is inferred; see Errors and optionals.
- **No union types.** `if c { 1 } else { "a" }` and `[1, "a"]` are errors, not `int | string`. Untagged unions would cost principal types, catch fewer bugs and put a runtime tag on every value. Variant types, `type Expr = Num(v) | Add(l, r)`, cover the cases that need alternatives.

**Optional annotations** are compiler-checked, never cosmetic. They constrain and do not convert.

```
x: u8 = 0                  // pins a numeric type; 300 here is an error
seen: {int: bool} = {}     // fixes an empty literal
visited: {(int, int)} = set()   // a set type
g: fn(int) -> int = sq     // a function type: takes an int, returns an int
fn f(a: [int]) -> int      // checked against the body
p: (int, _) = (1, "a")     // _ leaves part of the type to inference
y = int(x)                 // explicit conversion: call the type
```

Nothing requires an annotation except `extern` declarations, empty literals whose type is never determined, and overloads that differ only by type, which dispatch on their annotated parameters. Examples and the library should use annotations only where they carry meaning.

- **Type syntax.** Built-in names are `int`, `float`, `bool`, `str`, the fixed-width integers and the number types in Numbers. `[T]` array, `{K: V}` map, `{T}` set, `(A, B)` tuple, `(x: A, y: B)` named tuple, `T?` optional, and `fn(A, B) -> R` for functions, which is a declaration with the names removed.
- **Type aliases.** `type Pos = (int, int)` names a type. When the right side is a type, `type` makes an alias; when it lists constructors like `Num(v) | Add(l, r)`, it declares variants (see Variant types). An alias of a number type also converts: with `type M = Mod(1e9 + 7)`, `M(5)` is a value of `M`.

## Errors and optionals

Errors are crashes that can be caught, as in Python. Missing values are `null`, which belongs only to optional types. There is no `None` type to write and no exception hierarchy.

**Errors**

Every runtime failure is the same kind of trap: overflow, an out-of-bounds index, a missing map key, division by zero, reading past the end of input, unwrapping `null` with `!`, and `raise`. An uncaught trap prints its message and source line and exits with a nonzero status.

```
x = try { parse(line) } catch e { print(e.msg); 0 }   // an expression, like if
n = try int(s) or 0                                   // bare try: T?, null on error
raise "no path found"                                 // type never, like return
assert(lo <= hi, "bad range {lo} {hi}")                // an ordinary function
try { run() } catch e { if e.kind != "eof" { raise e } }   // rethrow
```

- **One error type.** `e` has `.kind` (`"overflow"`, `"index"`, `"key"`, `"div"`, `"eof"`, `"null"`, `"match"`, `"parse"`, `"assert"`, `"unset"` or `"raise"`) and `.msg`. There are no typed catch clauses; test `e.kind` and rethrow.
- **`try { ... } catch e { ... }`** is an expression whose branches unify like `if`. `catch` without a name is allowed.
- **Bare `try expr`** yields `T?`, with `null` if `expr` traps. It binds tighter than `or`, so `try int(s) or 0` reads as expected.
- **Control flow passes through `try`.** `return`, `break`, `continue` and labeled forms such as `break outer` work inside a `try` or `catch` block as they would in any other block.
- **`raise "msg"`** has type never, so it fits any branch. `raise e` rethrows a caught error unchanged.
- **`assert(cond, msg)`** is a library function, not a keyword. It traps with kind `"assert"` when `cond` is false, and `msg` is optional.
- **Implementation.** Memory is reclaimed by tracing from live values, never by scope exit, so unwinding has no cleanup to do and `setjmp`/`longjmp` in the C runtime is enough; no unwind tables or landing pads are needed. Each `try` body compiles to a closure called through `rt_try(fn, env)`, so locals it touches already live in the closure environment and `longjmp` cannot clobber them. Code outside a `try` pays nothing.
- **Stack overflow** from deep recursion is not catchable. The runtime runs the program on a large stack and reports `stack overflow` through a `sigaltstack` handler instead of a bare segfault.

**Optionals**

`null` is a value of every optional type `T?`. A bare `null` whose `T` is never determined is an error, like an empty literal. Unit, the result of a function that returns nothing, is separate from `null`.

```
best = null                     // best: int?, from later use
for x in xs { if best == null or x < best { best = x } }
fn index_of(arr, t) = { ... return i ... null }   // returns int?
record Node(val, left, right)   // Node(1, null, null) makes left and right Node?
```

- **Inferred optionality.** Each type variable carries a nullable flag that only goes from false to true. If `null`, a `T?` value or a bare `try` flows into a variable, field, parameter or return, that slot becomes `T?`. Because the flag never goes back, it is solved inside unification without general subtyping.
- **Lifting.** A plain `T` stored into a `T?` slot is wrapped automatically. A `T?` used where `T` is required is an error until it is narrowed.
- **Using an optional:** `x or d` supplies a default, `x!` unwraps or traps with kind `"null"`, and `x?.f` gives `null` if `x` is `null`. Defaults chain: `m.get(a) or m.get(b) or -1`.
- **`or` follows the left side's type.** On a `bool` it is logical or. On an optional it gives the left value unless it is `null`, so `x or default` reads as in Python. There is no truthiness, so `0`, `""` and `[]` never fall through, and `or` on a plain `int` or `str` is a compile error. A `bool?` on the left is also an error, since `false or true` would mean `false` as a default and `true` as logic; write `flag == true` or check for `null` first. `or` has Python's precedence, below comparisons, so `(m.get(k) or 0) > 5` needs its parentheses.
- **Narrowing.** After `x != null` or `x == null` in an `if`, `while`, `and` or `or`, a local is treated as `T` on the non-null path until it is reassigned. `while node != null { node = node.next }` type-checks.
- **Representation.** An optional record is a nullable pointer, so it costs nothing. Other optionals carry a tag next to the value, which also keeps `T??` correct, as with `m.get(k)` on a `{K: int?}`.

## Numbers

Numbers are statically typed machine types by default, with Python-style arithmetic rules layered on top. Arbitrary precision is a separate type, never automatic promotion, so arrays stay compact and loops stay vectorizable.

| Type | Meaning | Notes |
| --- | --- | --- |
| `int` | Default integer | Alias for `i64`; changed by pragma |
| `i8` `i16` `i32` `i64` `u8` `u16` `u32` `u64` | Fixed-width integers | Used when pinned by annotation or FFI |
| `float` | Default float | `f64`; `f32` also available |
| `big` | Arbitrary-precision integer | GMP integer (mpz) |
| `Mod(m)` | Integer modulo `m` | `+ - *` reduce automatically; `**` is fast power; `m` may be read from input |
| `rat` | Exact rational | GMP rational (mpq), for exact linear solves; later milestone |
| `bigfloat` | Arbitrary-precision float | GMP float (mpf); last priority |

**Rules**

1. A literal is "some number" until constrained. If nothing pins it, whole literals become `int` and fractional ones `float`. Literal syntax below says which literals are whole; `INF = 1e18` is one, so it is an `int`. An integer literal too large for `int` is a compile error with a hint to annotate `big`; where the context is already `big`, it is fine. The program-level pragma `#default int = big` changes the fallback, and because `int` is an alias resolved before checking, the whole program flips with no other change.
2. Implicit widening only: `u8` to `int` to `float`, and `int` to `big`, `Mod(m)` or `rat`, so `x: big = 1` and `total + count` just work. Arithmetic on integer types narrower than `int` promotes to `int`, so `s[i] - '0'` is an `int`, and storing back into a narrow slot is range-checked. Lengths and indices are `int`, so `i < a.len()` never mixes signed and unsigned. Narrowing and mixing signed with unsigned are compile errors; convert by calling the type, as in `u8(x)`.
3. `/` always yields a float, `~/` is floor division, and `%` takes the sign of the divisor, so `-7 % 3 == 2`.
4. `**` is power. An integer to an integer power stays an integer, and a negative exponent traps, except on `Mod(m)`, where `x ** -1` is the modular inverse and traps if none exists. An integer `**` that does not fit its type traps with kind `"overflow"`. On `Mod(m)` it reduces instead and never overflows. Bit operators are `& | ^ ~ << >>`.
5. **Shifts** trap with kind `"overflow"` if the amount is negative or at least the type's width, or if `<<` would lose a bit or change the sign, so `1 << 63` traps on `int` and fits in `u64`. `>>` on a negative number rounds down. `big` has no width limit. Wrapping types drop high bits on `<<`, as hashing expects, but still trap on a bad amount. Other `Mod(m)` types have no shifts.
6. Overflow traps, using checked arithmetic in the generated C (see Compiler architecture). Code that wants wraparound, such as hashing, uses the wrapping types below instead of turning checks off.
7. `big`, `rat` and `bigfloat` are GMP's `mpz_t`, `mpq_t` and `mpf_t`, so values cross the FFI boundary to GMP-using C code unchanged. The runtime links GMP instead of a hand-written bignum.
8. **Conversions.** Every conversion is a call to the type's name. Between numbers, `int(x)` truncates a float toward zero, and every narrowing conversion, such as `u8(n)` or `int(x)` on a huge float, is range-checked and traps if the value does not fit. Parsing uses the same names: `int(s)`, `float(s)` and `big(s)`. All of them work as `.map(int)` and, through uniform call syntax, as `x.int()`. Parsing is strict: the whole string must be a number, with an optional leading `+` or `-` and no spaces, so `int("3.7")`, `int(" 5")` and `int("")` trap with kind `"parse"`, and a number too large for the type traps with `"overflow"`. Integer types take a base from 2 to 36, with letters in either case and no `0x` prefix: `int("ff", base: 16)`, `s.big(base: 7)`. There is no `as` operator; `as` only renames imports. `char(n)` turns a byte value into a one-character string, since `str(b)` gives its number: `char(65)` is `"A"` and `s[i].char()` is the byte at `i` as a string. It takes any integer type, because byte arithmetic such as `'a' + 2` promotes to `int`, and traps with kind `"overflow"` outside 0 to 255. Despite the name, `char` is only this function, and writing it as a type is a compile error with a hint to use `u8`. `display(row)` and `display(grid)` draw a byte array and a byte grid as text, and `{b:display}` draws one byte. `display` is an ordinary overloaded function, so you can add overloads for your own types. It also draws grids, trees and graphs; see Printing and debugging. There is no `ord`: `'a'` is already a `u8`, so `s[i] - 'a'` needs no conversion.
9. **Limits.** `int.max`, `int.min` and the same on every fixed-width type, plus `inf` for floats. Arithmetic past `int.max` traps, which catches a careless `dist[u] + w` on an unvisited node.

**Literal syntax.** A number token keeps its spelling with underscores removed, so `0xFF_FF` is `0xFFFF` and `2.5e3` stays `2.5e3`. Its value is computed later, which is also where a literal too large for its type is reported.

- **Decimal.** Digits, then an optional fraction, then an optional exponent. A fraction is `.` followed by at least one digit, so `5.abs()` is `5` then `.abs()`, `0..n` is a range, and there is no `.5` or `5.`. An exponent is `e` or `E`, an optional `+` or `-`, and at least one digit: `1e9`, `2.5e+3`, `1E-3`. A whole part of more than one digit cannot start with `0`, so `007` is an error, as in Python, and `0.5` and `0e3` are fine.
- **Based.** `0x`, `0b` and `0o`, then digits in base 16, 2 or 8: `0xff`, `0b1010_0101`, `0o755`. The prefix is lowercase and hex digits may be either case. There is no fraction or exponent, so `0xe5` is `229`.
- **Whole or fractional.** A literal with no fraction and no exponent is whole. One with a fraction and no exponent is fractional even when the fraction is zero, so `1.0` is a `float`. One with an exponent is whole exactly when its value is: `1e9`, `2.5e3` and `1.0e3` are whole, and `1e-3` and `2.55e1` are fractional.
- **Underscores** go only between two digits of the literal's base: `1_000_000_007`, `0xFF_FF`. `1_`, `1__0`, `0x_FF`, `1_.5` and `1_e9` are errors, `_1` is a name, and `1._5` is `1` then `._5`, since the `.` has no digit after it.
- **After `.` or `?.`**, digits form a plain whole literal with no fraction or exponent, so `t.0.1` indexes twice instead of reading `0.1`.
- **Errors.** A literal runs on through any letters, digits and `_` that follow it, so the whole run is checked and reported at once. Any other character ends it. A `.` joins only as the one fraction and a `+` or `-` only right after the exponent's `e`, so `0x1e+5` is `0x1e + 5`. If a run has several problems, the leftmost one is reported:
  - a decimal digit outside the base: `invalid digit '2' in binary literal` for `0b102`
  - a letter that is not a digit of the base: `invalid suffix 'abc' on number` for `12abc`, `0xfg` and `1.5x`, where the suffix runs from that letter to the end
  - a prefix with no digits: `expected digits after '0x'`, marking only the prefix
  - `0X`, `0B` or `0O`: `base prefix must be lowercase: '0x'`
  - `e` or `e` and a sign with no digit after it, as in `1e`, `1e+` or `1ex`: `expected digits in exponent`
  - a misplaced underscore: `'_' must be between digits`
  - a leading zero: `leading zeros are not allowed; use '0o' for octal`

**Shorthand parameter syntax.** `$` and then decimal digits is one token, as in `$0` and `$12`. Like a number, it runs on through any letters, digits and `_` that follow, and any other character ends it, so `$0.1` is `$0` then `.1`, a tuple access. The leftmost problem is reported, with the span covering the whole run:

- no digit right after `$`: `expected digits after '$'`, marking only the `$`
- a letter or `_` after the digits: `invalid suffix 'abc' on '$0'` for `$0abc`, and `invalid suffix '_0' on '$1'` for `$1_0`
- a leading zero, as in `$01`: `leading zeros are not allowed after '$'`
- an index too large for `int`: `index after '$' is too large`

**Modular arithmetic.** `Mod(m)` is a number type whose `+ - * **` are always reduced modulo `m`, so a problem that says "print the answer modulo 1,000,000,007" needs no `%` anywhere:

```
type M = Mod(1e9 + 7)               // reads like the problem statement
ways: [M] = [0] * (n + 1)
ways[0] = 1
for i in 1..=n { ways[i] = ways[i - 1] * 2 + ways[i ~/ 2] }
print(ways[n])                      // already reduced; cannot overflow

n, m = read_ints(2)                 // a modulus given in the input
type R = Mod(m)
```

- `m` must be a literal or a top-level variable that is never reassigned, so a `Mod(m)` type always means one modulus. A function parameter is not allowed: `fn f(m) = { x: Mod(m) = 5; x }` would let `f(7) + f(11)` add values reduced by different moduli under one type. `Mod(p)` and `Mod(q)` are different types, so mixing them is a compile error.
- The modulus is evaluated exactly, so `Mod(1e9 + 7)` and `Mod(2**64)` are fine even though `2**64` does not fit in an `int`.
- **Wrapping types.** `wrap8`, `wrap16`, `wrap32` and `wrap64` are built-in aliases for `Mod(2**8)` to `Mod(2**64)`. They compile to plain machine arithmetic that wraps around, which is what hashing wants: `h: wrap64 = 0; for b in s.bytes() { h = h * 131 + b }`.
- Values are plain integers, and the modulus lives with the type, so `[Mod(m)]` is as compact as `[int]`.
- A modulus known at compile time lets the C compiler replace division with multiplication. A modulus read at run time uses Barrett reduction with a constant computed once, which is close in speed.

## Built-in collections

Strings, arrays, maps and sets are built in, homogeneous, and hashable or comparable structurally. There is no `char` type.

| Type | Literal | Notes |
| --- | --- | --- |
| String `str` | `"abc"`, `"x = {x}"`, `r"raw"` | Immutable bytes; every literal interpolates; see Strings and formatting |
| Array `[T]` | `[1, 2, 3]` | Growable and bounds-checked; `a[-1]` is the last element; `a[i..j]` copies a slice and `a.[i..j]` is a shared view; `+` concatenates and `* n` repeats |
| Map `{K: V}` | `{1: "a"}` | Hash map; any value without closures can be a key, hashed by its contents; `map(default: v)` makes one with a default value |
| Set | `set(1, 2, 3)` | Hash set; `x in s` tests membership; `\| & - ^` are union, intersection, difference and symmetric difference |
| Deque, priority queue | `deque()`, `heap()` | Library types; `heap` is a min-heap with an optional key function |
| Ordered map and set | `omap()`, `oset()` | Sorted keys with `lower_bound`, which Python lacks |

**Conventions**

- **Arrays, maps and sets are references,** like records: `b = a` and passing to a function share one collection, and a change through either name shows in both. `a += [x]` appends in place, like `push`, so an alias sees it too. Strings are immutable, so `s += "x"` always makes a new string.
- **Array slices copy.** `a[i..j]` returns a new array, so changing it never affects `a`. String slices share bytes, which is invisible because strings are immutable.
- **Assigning to a view** copies into the range: `a.[i..j] = b` traps with kind `"index"` unless `b` has length `j - i`, and works when `b` overlaps the range. `a[i..j] = b` is a compile error with a hint to use `.[`, since it would only write to a temporary copy.
- **Array views share.** `a.[i..j]` is a `[T]` over the same elements, so a write through either one shows in the other. It takes the same ranges as a slice, including `a.[i..]` and `a.[..j]`, and chains like any array: `solve(a.[1..])`, `g[r].[l..k].sum()`.
  - A view has a fixed length, so `push` or anything else that grows it traps. `v.copy()` makes an ordinary independent array.
  - If the source array grows, it may move to a new buffer. The view stays memory-safe but can stop sharing with the source. `--debug` builds trap on using a view after its source has moved or no longer covers its range.
  - Views are for arrays only. Using `.[` on a string is a compile error with a hint to use `s[i..j]`, which is already cheap.
- **Copying.** `x.copy()` copies `x` and every array, map, set and tuple inside it, all the way down, so `g2 = g.copy()` on a grid gives independent rows. Records inside are still shared. Two named arguments change that:
  - `depth: n` stops after `n` levels, so `a.copy(depth: 1)` is a shallow copy that shares its elements.
  - `records: true` copies records too, which makes a full deep copy. Objects reached twice are copied once, so shared structure and cycles are kept.
  - The value `.copy()` is called on is always copied, even when it is a record. Numbers, strings and closures are never copied, since they are immutable or shared by design.
- **Membership.** `x in c` means `c.contains(x)`, and `x not in c` is its negation. Both work on everything that can be iterated:
  - Arrays and views scan for an element equal to `x`.
  - Strings accept a `str` to find as a substring or a `u8` byte.
  - Sets test elements and maps test keys, in expected constant time.
  - Ranges, including open and stepped ones, compare against their bounds in constant time, so `x in 0..n` never loops.
  - Lazy chains run until the first match. A miss on an infinite chain never finishes.
  - A record or variant supports both by defining `fn contains(c: Bag, x)`. On any other type, or with an `x` of the wrong type, it is a compile error.
- **`m.keys()` and `m.values()`** return arrays in iteration order. Chains on a map, such as `m.filter { ... }`, still receive key-value pairs.
- **Maps and sets iterate in insertion order.** Updating a key keeps its position, removing one keeps the order of the rest, and adding it back puts it last. Printing still sorts.
- **Negative indices are literal only.** `a[-1]` and `a[-2..]` count from the end, but a computed index that comes out negative traps, so `dp[i - 1]` at `i = 0` is an error instead of a silent read of the last element.
- **A lookup that can miss returns an optional:** `m.get(k)`, `s.find(x)`, `a.find(pred)`, `a.position(pred)` and `bsearch`. `min` and `max` of an empty collection trap, as in Python.
- `m[k] += 1` on a missing key starts from zero for numeric values, which gives counters for free. The same goes for mutating a missing value in place: `m[k].push(x)` starts from `[]`, `m[k].add(x)` from an empty set and `m[k] += "s"` from `""`, which gives grouping for free. Reading a missing `m[k]` otherwise traps, while `m.get(k)` returns an optional, so `m.get(k) or 0` works.
- **Default values.** `map(default: v)` makes an empty map whose missing keys read as `v`:
  ```
  dist = map(default: INF)
  best = map(default: -INF)
  best[k] = max(best[k], x)              // no trap the first time k is seen
  groups = map(default: [])              // each missing key gets its own fresh []
  dist: {Pos: int} = map(default: INF)   // with a type, when inference needs one
  ```
  - **Reading does not insert,** unlike Python's `defaultdict`. `k in m`, `m.len()`, `m.get(k)` and iteration see only keys that were written, so a lookup never grows the map or changes a loop over it. Writing or updating, as in `m[k] += 1` or `m[k].push(x)`, starts from the default and stores the result.
  - **A mutable default is copied** for each missing key, with `.copy()`, so `map(default: [])` never shares one array between keys. This is the same guarantee as default arguments.
  - The default is part of the map, so `m.copy()` keeps it. Maps from `{}`, `to_map`, `counter()` and `group_by` have none.
  - This is the only use of `map(...)` as a constructor; it takes exactly one argument, named `default`, so it never conflicts with `xs.map(f)`. A default computed from the key is not supported; use `m.get(k) or f(k)`.
- Fresh-row constructors prevent aliasing: `grid(n, m, 0)` and `[0] * n` allocate new rows, and `[[0] * m] * n` is a compile error.
- Strings have `.split(sep)`, `.trim()`, `.words()`, `.lines()`, `.bytes()`, `.contains(x)`, `.find(x)` and `.reverse()`.
- **`s.extract_ints()`** pulls every integer out of any text, in whatever numeric type the context asks for: `"Sensor at x=-3, y=17".extract_ints()` is `[-3, 17]`. A `-` is a minus sign only when it does not follow a digit, so the range `"3-7"` gives `[3, 7]`. `s.extract_floats()` does the same for decimals.
- `s[i]` returns the byte at `i` as a `u8`, and `'#'` is a `u8` byte literal, so `s[i] == '#'` and `s[i] - '0'` work with no char type. A byte literal holds exactly one byte or one escape, so `''`, `'ab'` and `'é'` (two bytes in UTF-8) are errors. `s[i..j]` slices to a string. Indexing by UTF-8 code point, as `s.nth(i)`, is planned after v1.
- **Sorting returns a new array.** `a.sort()`, `a.sort_by(key)` and `a.reverse()` leave `a` alone and return the result, so they chain (`a.sort().reverse().take(3)`) and `x = a.sort()` is never a silent `null`. Sort in place with `a = a.sort()`. Every sort is stable, including `desc`, so equal elements keep their original order. `a.sort(desc: true)` sorts descending, and `sort()` uses the element type's ordering, so `[int]` sorts numerically. Sorting a huge array many times in a loop allocates a lot, and in arena mode none of it is reclaimed; `a.sort_in_place()` exists for that case.

## Strings and formatting

Every string literal interpolates, like a Python f-string with no `f` prefix. The format spec after the colon covers what Python's does, but each setting is its own short word, so a spec reads left to right with no symbols to decode.

```
"x = {x}"            // any expression inside the braces, including "{m["a"]}"
"{x:.3}"             // 3.142: three digits after the point
"{n:r3 fill0}"       // 007: right-align in width 3, padded with 0
"{name:l10}|"        // left-align in 10
"{n:bin r8 fill0}"   // 00000101: binary, right-aligned in 8, padded with 0
"{x=}"               // x=5, for debugging
"{xs:.2}"            // [1.00, 2.50]: a spec on a container applies to each element
"{row:display}"         // #..#.: bytes as text
"{state:pretty}"     // pretty-printed
"{grid:display i4}"     // bytes as text, pretty-printed with indent 4
"{x:.{p}}"           // precision from a variable
r"\d+{2}"            // raw string: no interpolation, no escapes
"{{literal}}"        // {literal}
```

**Format spec**

A spec is a list of words separated by spaces. Each word sets one thing and can be recognised on its own, so the words can come in any order and each setting appears at most once.

```
{n:r3 fill0}            {n:fill0 r3}          // the same
{x:.2 r10}              {n:hex}               {n:, r12}
{grid:display pretty}          {grid:display indent4 many}
{n:b r8 f0}             {n:bin r8 fill0}      // the same: words are prefix-matched
{n:base36}              {n:b7 r5 f0}          // any base; b7 is base7
```

| Word | Example | Output | Meaning |
| --- | --- | --- | --- |
| `.N` | `{x:.3}` | `3.142` | N digits after the point |
| `lN` `cN` `rN` | `{n:r5}`, `{s:c7}` | `   42`, `  ab   ` | Left, center or right in width N |
| `fillC` | `{n:r3 fill0}`, `{s:l6 fill.}` | `007`, `ab....` | Pad with C instead of spaces; needs an alignment |
| `hex` `HEX` `bin` `oct` | `{n:hex}`, `{n:bin r8 fill0}` | `ff`, `00000101` | Base 16 (lower or upper case), 2 or 8 |
| `baseN` | `{n:base7}`, `{n:b36 r6 fill0}` | `141`, `0000rs` | Any base from 2 to 36, with lowercase letters |
| `sci` | `{x:.2 sci}` | `3.14e+00` | Scientific notation, only when asked for |
| `,` | `{n:,}` | `1,234,567` | Thousands separators |
| `display` | `{b:display}`, `{row:display}`, `{grid:display}` | `#`, `#..#.`, lines of text | The drawn form, by calling `display(x)`: bytes as characters, plus grids, trees, graphs and any type with a `display` overload |
| `pretty` | `{x:pretty}`, `{x:p}` | (multi-line) | The pretty form |
| `wrapN` `indentN` `maxN` | `{grid:display i4}` | (multi-line) | Pretty-print options; any of them turns on the pretty form; see Printing and debugging |
| `one` `many` `auto` | `{state:many}` | (multi-line) | The `lines` option: never break, always break, or break when too wide |
| `=` after the expression | `{x=}`, `{x=:.2}` | `x=5`, `x=3.14` | Prints the expression's text, then its value |

- **Values are glued on.** A word that takes a value is written with the value attached, the way `r3` and `.3` already work: `fill0`, `indent4`, `wrap120`, `max20`. There is no punctuation inside a spec, so the `:` after the expression is the only colon.
- **Every word is prefix-matched,** like named arguments: `{n:b r8 f0}` is `{n:bin r8 fill0}`, `{row:d}` is `{row:display}` and `{x:i4 w120}` is `{x:indent4 wrap120}`. A word with a value attached only matches names that take a value, and a bare word only matches names that do not, so `m20` is `max20` while `m` alone is `many`. Most words need one letter; `oct` and `one` need two (`oc`, `on`). A prefix that fits two words is an error that lists them.
- **`fill` takes the word's last character** as its value, including characters that mean something elsewhere in a spec: `fill0`, `fill.`, `fill,`, `fill#`, `f*`. Everything before that character must be a prefix of `fill`. Space is the default, so it is never written; a fill from a variable uses `fill{c}`.
- **Width needs an alignment.** `{n:5}` and `{n:03}` are compile errors with a hint (`write {n:r5}` or `{n:r3 fill0}`), since a bare number says nothing about which side is padded. This drops Python's hidden rule that numbers default to the right and strings to the left. Alignment is `l`, `c` or `r`, not Python's `< ^ >`.
- **`.N` means decimal places.** In Python, `{x:.3}` means three significant digits, so `1234.5` becomes `1.23e+03`. Here it is always fixed-point. `.N` on an integer widens it to a float; on a string it is an error.
- **Zero fill keeps the sign first.** `{-7:r3 fill0}` is `-07`, where Python gives `0-7`.
- **Bases are one setting.** `hex`, `HEX`, `bin`, `oct` and `baseN` work on integer types and cannot be combined with each other, `.N` or `,`. Negative numbers keep their sign, so `{-5:bin}` is `-101`. A base outside 2 to 36 is a compile error when constant and traps with kind `"parse"` otherwise.
- **Type-checked.** The spec is checked against the value's type at compile time: `{s:hex}` on a string, a setting given twice, or an unknown word is an error that lists the valid words.
- **Values from expressions.** Any part of a spec can be `{expr}`, as in Python: `{x:.{p}}`, `{s:r{w}}`, `{grid:i{k}}`, `{s:r9 fill{c}}`. This also covers a fill that is a space or a brace. `x.fmt(".{p} r10")` takes a whole spec as a string.
- **Escapes,** in strings and byte literals: `\n \t \r \0 \\ \" \'` and `\xHH` for any byte. Any other escape is a compile error. Braces are escaped by doubling, as in `{{`.
- **Raw strings,** `r"..."`, have no interpolation and no escapes, for regex-like or brace-heavy text.
- **Multi-line strings,** `"""..."""`, drop the first newline and the indentation common to every line, so they can be indented with the code. `r"""..."""` is the raw form.

**Rounding and float output**

- **Ties round away from zero everywhere.** `round(2.5) == 3`, and `{0.125:.2}` is `0.13`, where Python gives `2` and `0.12`. Formatting works from the float's exact binary value, so the runtime uses its own exact float-to-decimal routine instead of `snprintf`.
- `round(x)` returns an `int`; `round(x, n)` returns a `float`.
- **Default float output.** `print(x)` and `"{x}"` use the shortest text that reads back as the same float, as Python's `repr` does, so `0.1 + 0.2` prints `0.30000000000000004` and `3.0` prints `3.0`. It never uses scientific notation, since some contest checkers reject `1e-07`; `0.0000001` prints in full. Contest output usually uses `{x:.9}` anyway.

## Printing and debugging

Every value prints the way it would be written in code, so what you read back is the syntax you write. Debug printing goes to stderr, so it never corrupts an answer on the judge.

**Default printing**

`print(x)`, `"{x}"` and `str(x)` produce:

| Value | Output |
| --- | --- |
| Array, tuple, named tuple | `[1, 2, 3]`, `(1, "a")`, `(x: 1, y: 2)` |
| Record, variant | `Point(x: 1, y: 2)`, `Add(l: Num(v: 1), r: Num(v: 2))` |
| Map, set | `{1: "a", 2: "b"}`, `set(1, 2)` |
| Optional, bool | the value or `null`, `true` |

- **Bytes print as numbers**, since a `u8` may be a count as easily as a character. `{b:display}` prints one as a character, `{row:display}` prints a byte array as text and `{grid:display}` a byte grid as lines; `b.char()` gives one byte's string in code.
- **Strings are quoted inside containers, not at the top level.** `print("hi")` prints `hi`, while `print(["hi"])` prints `["hi"]`, which makes a `"1"` versus `1` bug visible.
- **Maps and sets print in sorted key order** when their keys are comparable, so output is deterministic.
- **Cycles** through records print as `<cycle Node>` instead of looping forever.
- **`str` hooks** override the form for any type, including inside containers; see overloading.
- **Contest output** uses `join`, which calls `str` on each element: `print(a.join(" "))` prints `1 2 3`.

**Debug output (stderr)**

```
dbg(x)                      // [line 12] x = 5, and returns x
total = xs.map(f).dbg().sum()   // [line 13] xs.map(f) = [...], mid-chain
dbg(state, max: 20)         // takes the pretty-print options
dbg(row, "display", lines: Many)  // element spec, then options
eprint("dist", d)           // print, but to stderr
```

- **`dbg(x)`** prints the line number, the expression's source text and its value, then returns the value unchanged, so it can be dropped into any expression or chain. Rust's `dbg!` is the model. The value is pretty-printed: on one line if it fits, otherwise broken across lines, one element or field per line. An optional second argument is an element spec, as in `{}`. `dbg` is built into the compiler, since it needs the call's line and source text.
- **Without a label,** use `eprint("{state:pretty}")`, or `state.pretty()` for the string.

**Pretty-print options** are written the same way everywhere: as a program-wide default, in a call, or inside a string.

```
#pretty(indent: 4, wrap: 120)         // default for the whole program
dbg(state, lines: Many, max: 20)      // this call only
dbg(state, l: Many, m: 20)            // the same, with shortened names
"{state:many max20}"                  // the same options inside a string
"{state:m m20}"                       // shortened there too
s = state.pretty(lines: Many)         // the pretty form as a string
```

| Option | Meaning | Default |
| --- | --- | --- |
| `wrap` | Break a value across lines when it would pass this column | 80 |
| `indent` | Spaces per nesting level | 2 |
| `lines` | `Auto` breaks only when too wide; `One` never breaks; `Many` always does | `Auto` |
| `max` | Most elements shown per container, as in `[3, 1, 4, ... 99,950 more]` | 100 |

In code, the names start with different letters, so each can be shortened to one: `w`, `i`, `l`, `m`. Inside a string, values are glued on (`wrap120`, `i4`, `m20`), and `lines` is written as just its value: `one`, `many` or `auto`. The line width is called `wrap` so it is not confused with the padding width `r10` in a format spec.

- `One`, `Many` and `Auto` are the field-less variants of a built-in `type Lines = One | Many | Auto`, so they need no quotes.
- `x.pretty(...)` returns the pretty form as a string.
- `print` ignores these options, because it writes answers.
- `dbg` always quotes strings, so stray whitespace is visible.

**Drawing grids, trees and graphs**

`str(x)` is the form written in code, and `display(x)` is the drawn form. Only things with a picture have a drawn form: bytes, byte arrays, grids, trees, graphs and types that define it, so `display(5)` is a compile error. `display` is an ordinary overloaded library function that returns a string and prints nothing: `g.display().eprint()` draws to stderr, and `print(g.display())` or `print("{g:display}")` to stdout. Define `fn display(b: Board)` to draw your own type. Discarding the result of `display` is a compile error with a hint to use `.eprint()`.

- **Grids.** `g.display()` on a `[[T]]` or `[str]` gives an aligned block with no brackets. Byte grids print as characters, `bool` grids as `#` and `.`, and numbers right-aligned in equal-width columns, which is how Advent of Code draws its puzzles.

  ```
  #..#.
  .##..
  ```

- **Trees.** `t.display()` draws a tree like the `tree` command, and `t.display(label: v => "{v}: {val[v]}")` labels each node.

  ```
  1
  ├── 2
  │   ├── 4
  │   └── 5
  └── 3
  ```

  It works on library trees (`tree(n)`), and on recursive records and variants with no extra code: the compiler already derives their printing and knows which fields refer back to the same type, so `display(root)` draws a binary search tree or an expression tree directly. For anything else, `display(root, kids: n => n.kids)` takes a function that returns the children.
- **Graphs.** `g.display()` gives adjacency lists, one node per line, such as `1 -> 2 (w: 5), 3`. `g.dot()` returns Graphviz text for larger graphs. Drawing arbitrary graphs as 2D text is a hard layout problem and out of scope; a layered drawing for small DAGs may come later.

## Tuples, named tuples and records

Tuples are immutable values and records are mutable references, following Python's split. Tuples are passed by value and records by pointer. Both are built in, with no object-oriented features.

| Kind | Example | Semantics |
| --- | --- | --- |
| Tuple | `(1, "a")` | Immutable value, passed by value; `.0`, `.1`; hashable; ordered lexicographically; stored flat |
| Named tuple | `(x: 1, y: 2)` | A tuple with names; `.x` or `.0`; same value semantics |
| Record | `record Point(x, y)` | Mutable reference, passed by pointer; nominal name; `p.x = 5` mutates in place |
| Variant type | `type Expr = Num(v) \| Add(l, r)` | Several records grouped under one name; tested with `is` or `match` |

- **Destructuring:** `a, b = pair`, `(a, b) = pair` and `[n, m] = read_ints(2)`.
- **Constructing records:** arguments are positional or named, and fields may have defaults: `record State(pos, steps = 0)` is built with `State(p)`, `State(p, 3)` or `State(pos: p, steps: 3)`, which is also how records print.
- **Tuples are vectors.** On tuples of numbers with the same shape, `+` and `-` work element by element, `*` and `~/` by a number scale, and `-p` negates, so grid movement is `np = p + d`. A `[[T]]` grid can be indexed by a pair, `g[p]` for `g[p.0][p.1]`. Comparison stays lexicographic. Arrays do not do this, since `+` already concatenates them and `*` repeats them; numeric vectors of any length belong to the matrix library.
- **Changing one field:** `p.with(x: 5)` returns a copy of a tuple or record with that field replaced, since tuples cannot be mutated.
- **Equality, hash, order and printing** are derived structurally for every tuple and record. Override them with the hooks described under overloading.
- **Assignment never copies.** `b = a` makes two names for one record, and passing to a function passes the reference. Arrays, maps and sets work the same way. See Copying under Built-in collections for `.copy()`.
- **Recursive types need no special handling,** since a record is already a reference: `record Node(val, left, right)` with `left` and `right` holding a `Node` or `null` just works, and field types are inferred.
- **Keys are hashed by contents.** Tuples, arrays and records all work as map keys and set elements, compared and hashed structurally, so `seen.add(state)` works whether `state` is a tuple or an array. Keys are not copied on insert. Mutating an array or record after using it as a key breaks the map, so copy it first if it will change: `seen.add(state.copy())`. A `--debug` build checks each key's hash on lookup and when the table grows, and traps with kind `"key"` if a key was changed after insertion. A tuple that holds an array still shares that array, like Go slices.
- **C compatibility:** records pass to C by pointer and named tuples by value; see the FFI section.

**Variant types**

`type Expr = Num(v) | Add(l, r)` declares several records at once and groups them under one name, so a `[Expr]` can hold any of them. This is how to type expression trees, instruction lists and nested data such as Advent of Code's packet lists, since there are no unions.

```
type Shape = Circle(center, r) | Rect(corner, w, h)

s = Rect(corner: (0, 0), w: 3, h: 4)    // named or positional, like records
if s is Rect { print(s.w * s.h) }       // narrowed to Rect, so fields work by name
area = match s {
  Circle(c, r):  3.14 * r * r         // patterns bind by position
  Rect(_, w, h): w * h
}

type Expr = Num(v) | Add(l, r) | Mul(l, r)
type Instr =                            // long types: one variant per line
  | Inc(reg)
  | Jnz(reg, off)
  | Halt
```

- **Fields are named.** In `Circle(center, r)`, `center` and `r` are field names, and fields may be annotated like parameters: `Circle(center: (int, int), r: float)`.

- **Each variant is a record.** It is constructed, mutated, compared, hashed and printed exactly like one, with field types inferred. Variants order by declaration order, then by fields. A variant with no fields, like `Halt`, is a single shared value. A `type` needs at least two variants; a single one is a `record`.
- **Shared fields.** If every variant of a type has a field with the same name, it can be used on the type itself without narrowing: with `type Shape = Circle(color, c, r) | Rect(color, corner, w, h)`, `s.color` works on any `Shape`, and so do `s.color = "red"` and `s.with(color: "red")`. The field's types must unify across variants. A field that some variant lacks is a compile error that names that variant. Fields may sit at different positions; the compiler branches on the tag when they do, and uses a plain load when they share a position.
- **`x is Add`** tests the variant. In an `if`, `while`, `and` or `or`, it narrows a local the same way a `null` check does, so the variant's fields can be used directly. `x is not Add` is its negation and narrows on the path where it is false. The right side is a variant name or a variant, record, tuple or array pattern; `x is int` is a compile error with a hint to use an overload.
- **No exhaustiveness checking in `match`.** A `match` that forgets a variant fails at run time, like every other mistake. Overloads on variants are checked: a call that leaves a variant uncovered is a compile error; see Overloads on variants.

## Pattern matching

`match` takes a value apart by shape, in the spirit of Python 3.10. It works on any value, not only variants, and its most common use is splitting input lines.

```
match line.words() {
  ["inc", r]:      regs[r] += 1
  ["jnz", r, off]: if regs[r] != 0 { pc += int(off) - 1 }
  ["out", ..rest]: print(rest.join(" "))
  _:               raise "bad line: {line}"
}

fn eval(e) = match e {
  Num(v):    v
  Add(l, r): eval(l) + eval(r)
  Mul(l, r): eval(l) * eval(r)
}

d = match m.get(k) { null: 0; v if v > 0: v; _: -1 }
```

- **Patterns:** literals (numbers, strings, `'#'` bytes), names that bind, `_`, tuples, arrays of a fixed length with an optional `..rest`, records such as `Point(x, y)`, variants such as `Add(l, r)`, and `null`. They nest.
- **Each shape has its own pattern.** `(a, b)` matches a tuple, including a named tuple by position, `[a, b]` an array, and `Point(x, y)` a record or variant. Using the wrong one is a compile error, so `(a, b)` never converts an array. Tuple and record patterns have one possible shape, so assigning to one traps only if a pattern nested inside it can fail, as in `(1, b) = p`.
- **Arm syntax** is `pattern: body`, like Python's `case pattern:` without the keyword. The colon cannot be misread: inside `match { }` there are only arms, and a colon inside a pattern's parentheses, as in `Rect(w: x)`, belongs to that pattern. A `match` body looks like a map literal on purpose, since it reads as a lookup table.
- **Guards:** `pat if cond: ...` adds a condition.
- **Arms** are tried in order and separated by newlines or `;`. An arm's body is an expression or a braced block. A block body ends the arm at its closing `}`, so the next arm can follow on the same line with no `;`: `match x { 0: { a += 1; b = 0 } 1: b += 1; _: {} }`.
- **`{` after an arm's colon always starts a block**, as after `=>` or `fn ... =`. An arm that returns a map literal wraps it in parentheses: `k: ({1: 2})`.
- **As an expression,** the arm bodies unify like `if` branches. As a statement, their values are ignored.
- **No match** traps with kind `"match"`. Add `_:` to handle the rest.

**Patterns outside `match`**

```
if e is Add(l, r) { l + r }                 // safe: tests, then binds
if line.words() is ["inc", r] { regs[r] += 1 }
Add(l, r) = e                               // asserts: traps if e is not an Add
[cmd, arg] = line.words()                   // traps on the wrong length
```

- **`x is pattern`** is `true` when the value matches. Its names are bound in the rest of an `and` chain and on the true path, so `if e is Add(l, r) and l > 0 { ... }` works. A pattern under `or` or `is not` cannot bind names.
- **Assigning to a pattern** takes the value apart or traps with kind `"match"`, like `x!` does for `null`. Its names follow the normal assignment rule, and `let` makes them all new bindings.

## Functions, closures and overloading

Functions are first-class, and any function can be called as a method on its first argument. Parameters can have defaults and arguments can be named. Any name can be overloaded, by number of parameters or by annotated parameter types.

**Closures**

- Lambdas are `(x) => x + 1` and `(a, b) => a + b`, the syntax of JavaScript and C#. The parentheses can be dropped for one untyped parameter, `x => x + 1`, and `() => 0` takes none. Parameters can be annotated like `fn` parameters, `(p: Point) => p.x`, and so can the result, `(x: int) -> int => x * 2`. A block body, `x => { ... }`, follows the block rule. Lambdas capture variables by reference.
- `=>` is not `->`, because `->` already marks return types: `(x: int) -> int` alone would not say whether `int` is the result type or the body.
- **Shorthand closures,** as in Swift. Braces in an expression make a closure whose parameters are `$0`, `$1` and so on:
  ```
  lines.map { int($0) }
  edges.filter { $0.w > 3 }.sort_by { $0.w }
  xs.fold(0) { $0 + $1 }
  pairs.map { $0.0 + $0.1 }         // $0 is a tuple; .0 is its first field
  xs.map({ $0 * 2 })                // also fine inside the parentheses
  ```
  - **Scope is the braces.** `$0` belongs to the nearest shorthand braces around it, so `lines.map { int($0) }` does what it says. Braces of an `if`, `match` or `for` inside the closure are ordinary blocks: `{ if $0 > 0 { $0 } else { 0 } }`.
  - **Parameter count** is the highest `$n` used plus one, so `{ $1 }` takes two and ignores the first. Braces with no `$n` take no parameters.
  - **Nesting.** An inner shorthand closure cannot reach the outer one's `$0`; name the outer parameter with `=>`: `grid.map(row => row.map { $0 + row.len() })`.
  - The body is a block, so it can hold statements and its value is its last expression. A trailing closure can start with a typed local: `xs.map { y: int = $0; y * 2 }`. Inside parentheses, `f({ y: int = $0; ... })` would read as a map literal, so that case uses `=>`.
  - Using `$0` outside any shorthand braces is a compile error.
- **Trailing closures.** A shorthand closure written after a call's parentheses is passed as its last argument, and empty parentheses can be left out: `xs.fold(0) { $0 + $1 }`, `xs.map { $0 * 2 }`. The `{` must be on the same line as the call. A trailing closure is not allowed in the head of an `if`, `while`, `for` or `match`, where `{` starts the body, so write `if xs.any({ $0 > 0 }) { ... }` there.
- They compile by closure conversion: an environment struct plus a function pointer, inlined when the closure does not escape.
- Record fields may hold closures, but this is discouraged: such records cannot be hashed, compared or passed to C.

**Uniform call syntax.** `x.f(y)` is sugar for `f(x, y)`. The compiler tries a field named `f` first, then a free function. Any library function over a graph therefore becomes a graph method with no extra declaration.

**Default and named arguments.** `fn f(a, k = 1)` gives `k` a default, and a caller can name any argument after the positional ones: `heap(key: { -$0 })`, `t.display(label: v => "{v}")`. The library relies on this for optional arguments such as `read_ints()` without a count.

- **Defaults are evaluated on every call** that leaves them out, never once at definition, so `fn walk(u, seen = set())` gets a fresh set each time. This avoids Python's shared mutable default.
- A default may use earlier parameters: `fn sub(a, lo = 0, hi = a.len())`.

**Shortened argument names.** A named argument can be any prefix that picks out exactly one parameter, so nobody has to remember whether it was `address` or `addr`:

```
fn f(age, address, name) = ...
f(12, "Main St", "john")              // positional
f(address: "Main St", name: "john", age: 12)  // named, in any order
f(ad: "Main St", ag: 12, n: "john")   // shortened
dbg(state, ind: 4, l: Many)

record Box(width, height)
Box(w: 3, h: 4)                       // construction is a call, so this works
b.width * b.height                    // field access is always exact
```

- An exact name always wins, so a parameter `n` beside `name` is still reachable as `n`.
- A prefix that fits two names is a compile error that lists them: `a:` could be `age` or `address`.
- Prefixes work only for `name:` arguments in a call: function calls, record and variant construction, and `.with()`. Field access with `.` and field names in patterns are always exact, as are variables, functions and types.
- Adding a parameter or field can make an old prefix ambiguous. The error then names both candidates, which is a fair trade for code that is written once.
- Named arguments use `:`, not Python's `=`, so a printed record like `Point(x: 1, y: 2)` is also valid code.

**Variadic functions.** `..` before the last parameter collects the remaining arguments into an array, the same `..` that means "the rest" in patterns. `..` before an argument spreads an array into the call. All the collected arguments share one type, since arrays are homogeneous.

```
fn min(first, ..rest) = rest.fold(first, (a, b) => if b < a { b } else { a })
min(3, 1, 2)
min(..xs)
```

`print` and the typed readers `read(...)` and `read_rows(...)` take arguments of mixed types, or types as arguments, so they are compiler built-ins rather than library functions.

**Overloading.** Any function, operator or hook can have several definitions. They are told apart by number of parameters or by annotated parameter types, and an unannotated parameter matches anything. This is what lets the library define `display` for grids, trees and graphs, and `min(a, b)` next to `xs.min()`.

```
record Point(x, y)

fn ==(a: Point, b: Point) = a.x == b.x and a.y == b.y
fn +(a: Point, b: Point) = Point(a.x + b.x, a.y + b.y)
fn str(p: Point) = "<{p.x}, {p.y}>"
fn *(a: Vec, b: int) = ...
fn *(a: int, b: Vec) = ...    // 2 * v is its own definition
```

- Dispatch looks at all annotated parameters, so mixed types need one annotation per parameter. The most specific match wins, and two equally specific matches are an error.
- No implicit conversion applies to user-defined overloads, and builtin numeric widening stays in the builtin table.
- A fully annotated body is checked at its definition. Unannotated parameters keep it generic, checked at instantiation.
- Two definitions that could accept the same call equally well are an error at the second definition, and that includes parameter counts that overlap through defaults. A literal argument that fits more than one overload, such as `f(1)` with `f(x: int)` and `f(x: float)`, takes its default type.
- Overloadable operators are `+ - * / ~/ % ** @ \ ==` and unary `-`. The hooks `cmp`, `hash` and `str` customize derived behavior, and `contains` defines `in` and `not in`.
- `==`, `hash` and `cmp` are derived structurally. Overriding `==` without `hash` is an error. `cmp(a, b)` returns negative, zero or positive and derives `< > <= >=`, `sort` and priority queue ordering.
- `str` controls both `print(p)` and `"{p}"`, and containers call it on their elements.

**Overloads on variants.** Overloads can take the place of a `match`. If a function has an overload for each variant, it can be called on the variant type itself, and the compiler picks the overload from the value's variant at run time:

```
type Shape = Circle(c, r) | Rect(corner, w, h) | Tri(a, b, c)

fn area(s: Circle) = 3.14 * s.r * s.r
fn area(s: Rect) = s.w * s.h
fn area(s) = 0.0                      // the rest: unannotated matches anything

shapes = [Circle((0, 0), 2), Rect((0, 0), 3, 4)]   // [Shape]
total = shapes.map(area).sum()        // each element calls its own overload
```

- **Resolution.** For an argument whose type is a variant type, the call is resolved once per variant, as if the argument had been narrowed to that variant. The usual rules apply: the most specific overload wins, an overload on the whole type (`s: Shape`) fits every variant, and an unannotated parameter fits anything and is instantiated with that variant's type. If every variant picks the same definition, it is an ordinary call. Otherwise the compiler generates the `match`.
- **Checked at the call.** A variant with no fitting overload is a compile error that names it, so adding `Hex` to `Shape` points at every call that needs a new overload. Without a fallback, this is exhaustiveness checking, which `match` does not have.
- **Results unify** across the chosen overloads, like `match` arms.
- **Everywhere overloads go.** This works through uniform call syntax (`s.area()`), for a function passed as a value (`shapes.map(area)`), and for operators and hooks, so `fn str(c: Circle)` and `fn cmp(a: Rect, b: Rect)` customize printing and ordering per variant.
- **Several variant arguments.** When more than one argument has a variant type, every combination is resolved, as in `fn hits(a: Circle, b: Rect)`. Each combination must resolve, and a fallback such as `fn hits(a, b) = false` covers the rest.
- **Optionals are not variants.** A `Shape?` must be narrowed with a `null` check first.
- **Cost:** one branch on the tag, the same code a hand-written `match` produces.

**Memoization.** A `memo` modifier before `fn` caches results by arguments, which covers most dynamic programming. Array, map and set arguments are copied into the cache key, so a caller that mutates its state after the call, as in backtracking, cannot corrupt the cache. The cache does not see globals the function reads, so with several test cases call `f.clear()` before each one.

## Imports

A program can import other source files, mainly so Advent of Code days can share parsing and grid helpers and so a personal library of templates can be reused. There are no packages, no `__init__` files and no manifest: a module is one file, and a folder is only part of a path.

```
import geom                 // geom.sher next to this file
import aoc.parse            // aoc/parse.sher; the module is named parse
import aoc.parse as p       // rename
import grid2.*              // everything in grid2, unqualified
import aoc.input.{lines, ints}  // just these names, unqualified

pts = read_lines().map(parse.point)
print(geom.dist(pts[0], pts[1]))
a = geom.Point(1, 2)
b = a + geom.Point(3, 4)    // geom's + on Point, found without a prefix
print(a.dist(b))            // geom's dist, found through Point's module
```

**Lookup.** `import a.b` loads `a/b.sher` relative to the importing file. If it is not there, the compiler looks in one user library folder, set by an environment variable, so personal templates are available from any day's folder.

**The standard library is always in scope.** Every library name is available unqualified with no import, as if star-imported.

**Your modules are accessed with a dot.** `import geom` binds the name `geom`, and its contents are reached as `geom.dist`, `geom.Point` and so on. Every top-level name in a module is public; there are no private names.

**Selectors pick what comes in unqualified.** Whatever follows the module path says what to take, so there is one keyword and it reads left to right:

- `import geom.*` brings every name in `geom` into scope unqualified.
- `import geom.{dist, Point}` brings in just those names.
- Both forms still bind `geom`, so `geom.dist` keeps working.
- `.*` and `.{...}` can only end a path, so `import a.b.*` is fine and `import a.*.b` is a syntax error.
- If two imports bring in the same name, they merge as overloads when their parameter types differ. A call that matches both equally is a compile error naming both modules, and a prefix like `geom.dist` resolves it.

**Calls found through the type.** Uniform call syntax and operators would be useless on types from a plain `import` if they only saw unqualified names, so they also look in the module that defined each argument's type:

- `x.f(y)` tries a field `f`, then `f` in scope, then `f` in the module that defined the type of `x`.
- An operator or hook (`+`, `==`, `cmp`, `hash`, `str` and the rest) on a record or variant also looks in the module that defined it, so `a + b`, `print(p)` and sorting work on `geom.Point` without a prefix.
- Plain calls like `dist(a, b)` and calls on builtin types like `5.sq()` do not do this; write `geom.dist(a, b)` and `geom.sq(5)`.

**Shadowing is silent.** A name defined in your file hides a library or imported name with no warning, and a local variable can hide a module name. Two details:

- A definition with the same parameter types replaces the library's version. One with different parameter types adds an overload, so defining `fn min(a: Point, b: Point)` leaves `min(3, 4)` working.
- Shadowing only affects the file that does it. Library code and other modules keep calling their own definitions, so defining your own `find` does not break `dsu`.

**What an imported file may contain.**

- Anything a program may contain. Its top-level statements run once, before the importer's, in the order imports are first reached. That is how a module sets constants such as `DIRS` or a precomputed table.
- Its globals belong to it and are reached as `geom.EPS`.
- `#in` and `#out` blocks are ignored on import but still run when the file itself is tested, so a library file can carry its own tests.
- Program-level pragmas such as `#default int = big` and `#pretty` belong only to the main file and are an error elsewhere. Library code is generic over the `int` alias, so it follows the main file's choice.
- Cyclic imports are an error.

**Cost.** Only functions that are called get compiled, so importing a large helper file costs nothing at runtime. Unannotated functions are checked where they are used, so an error inside an imported function shows the call site in your file and the chain of imports.

## Iterators and chaining

Every collection and range supports method chaining, so a pipeline reads left to right as the data flows.

```
best = read_lines()
  .map { $0.extract_ints().sum() }
  .filter { $0 > 0 }
  .sort(desc: true)
  .take(3)
  .sum()
```

- **Sources:** arrays, strings, sets, maps (as key-value pairs), ranges, open ranges such as `0..`, and `(0..n).step(2)`.
- **Transform:** `map`, `filter`, `flat_map`, `zip`, `enumerate`, `take`, `skip`, `take_while`, `windows(k)`, `chunks(k)`, `reverse`, `sort`, `sort_by(key)`, `unique`, `scan(init, f)` (running totals, so prefix sums are `a.scan(0, +)`), `pairs()` (every `i < j` pair), `combinations(k)` and `permutations()`.
- **Reduce:** `sum`, `product`, `min`, `max`, `min_by`, `max_by`, `count`, `any`, `all`, `find`, `position`, `fold`, `reduce`, `join`. `find` and `position` return optionals, `sum` of nothing is `0`, and `min` or `max` of nothing traps.
- **Collect:** `to_array`, `to_set`, `to_map`, `counter()` (a map from element to count) and `group_by(key)`.
- **Lazy and eager.** A chain that starts from a range is lazy, so `(1..).filter(is_prime).take(3)` stops after three. A chain that starts from a collection is eager and each stage returns an array, so `xs.map(f)[0]` works. This is Kotlin's split between collections and sequences.
- **Fusion.** A later optimization pass fuses visible `.map().filter().sum()` chains into one loop. It only fuses lambdas that do no I/O and assign to no captured variable, so it never changes what a program prints.
- Lambda parameter types come from the receiver, so chains need no annotations.
- **Chains replace nested calls.** Every function works in chain position, `print` included, so `print(sum(set(xs)))` is `xs.to_set().sum().print()`. Adding a step means typing `.f()` at the end instead of jumping back to wrap the line in parentheses. There is no pipe or composition operator; `x => f(g(x))` composes when a function value is needed.

**Parallel iterators.** `.par()` in a chain runs the rest of the chain across all cores. It is the language's only parallel feature, with no threads, channels or `async`.

```
// AoC 2015 day 4: first number whose MD5 starts with six zeros
ans = (1..).par().find(n => md5("{key}{n}").starts_with("000000"))

// try every obstacle position, count the ones that make the guard loop
cells = (0..n).flat_map(r => (0..m).map(c => (r, c)))
loops = cells.par().filter { g[$0] == '.' and loops_with($0) }.count()
```

- **Same answer as without `.par()`.** Deleting `.par()` never changes the result. Ordered results keep their order: `map(...).to_array()` is in input order, and `find` and `position` return the first match by index, not whichever thread finished first. Work is split into chunks of a fixed size that does not depend on the number of cores, and partial results are combined in index order, so even a float `sum` is the same on every run and every machine.
- **Allowed after `.par()`:** `map`, `filter`, `flat_map`, `enumerate`, then any reduce or collect step. `sum`, `product`, `min`, `max`, `count`, `any`, `all`, `find`, `position`, the `_by` forms and every collect work as they do serially. `reduce` needs an associative function, as in `reduce(+)`. The compiler cannot check that, so a non-associative one gives an unspecified result. `fold` is not allowed, because chunk results cannot be combined with its step function; use `map` and then `reduce`. Steps that depend on order across elements, such as `sort`, `scan`, `windows` or `take_while`, are compile errors after `.par()`; put them before it.
- **Infinite ranges.** `(1..).par()` must end in `find`, `position`, `any` or `all`. Threads take chunks in order and stop once a match is found and every earlier chunk is done.
- **Lambdas may read anything but write only their own data.** Inside a parallel step, including any function it calls, assigning to a global or a captured variable is a compile error, and so is mutating an array, map, set or record that was not created during that call. Reading captured and global data, including a large grid or map, is fine. The check is conservative: if the compiler cannot tell where a value came from, mutating it is an error. This is a stricter form of the rule fusion already uses.
- **No stdout or stdin.** `print`, `put`, `has_input` and the `read_` family are compile errors in a parallel step, because their order would be random. `dbg` and `eprint` are allowed and write whole lines to stderr, possibly interleaved.
- **`memo` functions** called from a parallel step keep one cache per thread, so they stay correct but do not share results between threads.
- **Traps.** If an element traps, the remaining threads stop, and the trap from the lowest index is raised in the caller, where `try` can catch it.
- **Nesting.** A `.par()` inside a parallel step runs serially.
- **Thread count.** One thread per core by default. `#par(threads: 4)` sets it for the program, and `#par(threads: 1)` makes every `.par()` serial, which helps when debugging.
- **Implementation.** The runtime starts a thread pool the first time `.par()` runs. Threads claim chunks with an atomic counter, and each allocates from its own blocks, so allocation needs no lock. Garbage collection never runs during a parallel step. A parallel chain is compiled as one fused loop body per chunk.

## Input and output

Every function that consumes input starts with `read_`, so there is one family to remember, and `has_input()` checks for more without consuming any. Input is read in one buffered gulp and parsed from memory, which keeps it fast.

| Function | Returns | Meaning |
| --- | --- | --- |
| `read_int()` | `int` | Next whitespace-separated token as an integer |
| `read_float()` | `float` | Next token as a float |
| `read_word()` | `str` | Next token as a string |
| `read_line()` | `str` | Next line, without the newline |
| `read_ints(n)` | `[int]` | Next `n` integers; with no `n`, the rest of the current line |
| `read_floats(n)` | `[float]` | Same, for floats |
| `read_words(n)` | `[str]` | Same, for words |
| `read_lines(n)` | `[str]` | Next `n` lines; with no `n`, all remaining lines |
| `read_all()` | `str` | Everything left in the input |
| `read(int, float, str)` | `(int, float, str)` | One typed tuple from the next tokens |
| `read_rows(n, int, int, int)` | `[(int, int, int)]` | `n` rows of typed tuples, such as edge lists |
| `read_grid()` | `[[u8]]` | All remaining lines as a mutable byte grid |
| `read_blocks()` | `[[str]]` | All remaining lines, split into groups at blank lines |
| `has_input()` | `bool` | True while anything other than whitespace remains; reads nothing |

```
n = read_int()
a = read_ints(n)
(u, v, w) = read(int, int, int)
edges = read_rows(m, int, int, int)
cells = read_line().split(",").map(int)
x: big = read_int()
r: rat = read_float()
bs: [big] = read_ints(n)
```

- **Numeric types come from context.** `read_int()` and `read_ints(n)` return any integer type (`int`, `u8`, `big`, `Mod(m)`), and `read_float()` returns any fractional type (`float`, `rat`, `bigfloat`). Inference picks the type from a declared type or later use, and falls back to the program default. The Returns column above shows the defaults, where `int` means whatever `int` currently is: `i64`, or `big` under `#default int = big`. A `rat` is read exactly from decimals such as `1.25` or fractions such as `3/4`.
- Token readers skip any whitespace, including newlines. `read_line()` returns the rest of the current line if it has text. If only whitespace remains after a token read, it first consumes that remainder and returns the following line, which avoids the classic Java mix-up of `nextInt` followed by `nextLine`.
- A custom delimiter uses string methods: `read_line().split(sep)`, or `s.extract_ints()` to pull every integer out of any string.
- Reading past the end of input traps; test with `has_input()`, as in `while has_input() { total += read_int() }`. A trailing newline does not count as input, so that loop is safe.

**Output.** `print(a, b)` writes its arguments separated by spaces plus a newline, `put(x)` writes without a newline, and output is buffered and flushed at exit. `flush()` is available for interactive problems. `eprint` and `dbg` write to stderr; see Printing and debugging.

## Standard library

Graphs, trees, matrices and algorithms are library code written in the language itself, not compiler features. Uniform call syntax turns each function into a method, and only the functions a program calls are compiled, so the library can grow without slowing compilation or touching the compiler.

| Area | Examples |
| --- | --- |
| Graphs | `graph(n)`, `g.edge(u, v, w)`, `g.arc(u, v)`, `g.bfs(s)`, `g.dijkstra(s)`, `g.topo_sort()`, `g.components()`, `g.bridges()`, `g.display()`, `g.dot()`; weights are generic over `int` and `float` |
| Trees | `tree(n)`, parent and depth arrays, Euler tour, LCA, `t.display()`, `display(root, kids: f)` |
| Data structures | `dsu(n)` with `find` and `union`, Fenwick tree, segment tree, monotonic stack |
| Grids | `grid(n, m, v)`, `g[p]` and `g.inside(p)` for a pair `p`, `neighbors4(p)`, `neighbors8(p)`, `manhattan(p, q)`, find a value, `g.display()` |
| Search | `bsearch`, `lower_bound`, `upper_bound` |
| Math | `min(a, b, ...)`, `max`, `abs`, `gcd`, `lcm`, `ceil_div`, `isqrt` (exact), `popcount`, `bit_length`, `pow_mod`, sieve, factorials and binomials |
| Strings | prefix function, Z function, rolling hash |
| Matrices | `A @ B`, `A ** k`, `A \ b` (solve), `det`, `inv`, `transpose`; exact solving over `rat` |

- Matrix syntax needs operator support in the checker: `@` for multiply, `**` for power (needed for modular Fibonacci-style problems) and `\` for solve. The builtin cases are hardcoded; user-defined versions use the overload hooks.
- Linear solving starts as hand-written LU with partial pivoting, about 50 lines, not LAPACK.
- A library test file calls every function at least once, because generic code is only checked when instantiated.
- Trees stored as parent and child index arrays remain the fast default; a recursive `record Node` suits parsed or expression trees.

## Sample tests

A program can carry the examples from the problem statement as plain text, pasted with no quotes or escapes. The compiler's `test` command runs the program on each one and compares its output.

```
#in
3
1 2 3

#out
6

#in samples/3.in      // from files, relative to the source file
#out samples/3.out

#in input.txt         // no #out: just run it and show the output
```

- **Directives are whole lines.** A line counts only if it is exactly `#in`, `#out` or `#end`, optionally followed by a file path. Advent of Code grids often start lines with `#`, and `#..#.` is still data. A matching line inside a multi-line string is part of the string.
- **A block** is the lines between its directive and the next directive or the end of the file. Tests usually go at the bottom; if code follows them, close with `#end`.
- **Blank lines at the start and end of a block never count,** so blocks can be spaced out freely. The program's input always ends with exactly one newline.
- **Output is compared line by line,** ignoring trailing spaces on each line and trailing blank lines. Blank lines in the middle are kept and compared.
- A directive line may end with a `//` comment. Inside a block, `//` is data.
- An `#in` with no `#out` just runs, which suits a real Advent of Code input with no known answer.
- A normal run ignores these blocks, so the file submits unchanged. `#` directives are the same family as `#pretty` and `#default`, so `test` is not a reserved word.
- Output written with `dbg` and `eprint` goes to stderr and is shown but not compared.

## Memory, FFI and concurrency

Memory is managed automatically by a garbage collector, with an arena mode for programs that build their data once. The choice affects speed and memory use, never what a program means.

**Memory**

- **Default: garbage collected.** The runtime has its own small mark-sweep collector that never moves objects. It can only run when the program allocates, and array access and arithmetic pay no collector cost.
- **Arena mode.** `#mem arena` uses a growing bump allocator that never frees, which is fastest when a solution allocates once. `#mem gc` is the default. Like other program-level pragmas, these belong only to the main file.
- **Parallel steps.** Nothing is collected during a `.par()` step, so memory it allocates can only be reclaimed after it finishes.
- **Rollout.** Until the collector is implemented, every program runs in arena mode.
- Value and reference rules are in the tuples, named tuples and records section.

**C FFI.** Declared with `extern fn`, where annotations are required.

```
extern fn strlen(s: str) -> int
extern fn sqrt(x: float) -> float
```

| Language type | C side | Status |
| --- | --- | --- |
| `int`, `i8` to `u64`, `float` | Matching C integer and double types | v1 |
| `str` | NUL-terminated `char*` | v1; see below |
| Array `[T]` | `T*` plus length | v1 |
| Record, or named tuple by pointer | `struct*` | v1 |
| Named tuple by value | C struct passed by value | v1; the generated C passes the struct, so the C compiler handles the ABI |
| `big` | GMP's `mpz_t` layout, passed by pointer | v1 |

**Strings at the boundary.** There is no separate C string type. A `str` is bytes plus a length with no terminator, and a slice shares memory with its source, so passing a `str` to an `extern fn` passes a NUL-terminated copy, and a `char*` returned as `str` is copied up to its NUL. The copies are collected like any other value. A string that contains a `\0` byte would be cut short in C, so passing one traps.

**Pointers held by C.** The collector cannot see memory owned by C, so C code must not keep a pointer to a Sherbet value after the `extern fn` returns.

**Concurrency.** Parallel iterators (`.par()`, see Iterators and chaining) are the only concurrency. There are no user-visible threads, locks or channels. Workers allocate from their own blocks and collection runs only between parallel steps, so the collector never has to stop a running thread.

## Compiler architecture

The compiler is a short pipeline that emits one C file and lets a C compiler finish the job.

1. **Parse.** Lex and parse each file, and set aside `#in`/`#out` blocks and pragmas.
2. **Resolve.** Load imports, build each module's scope with the standard library underneath it, and bind names.
3. **Infer.** Unify types, solve optionality and resolve argument prefixes and overloads.
4. **Monomorphize.** Make one copy of each generic function per set of argument types, starting from the code that actually runs, so uncalled functions are never compiled.
5. **Check.** Run the checks that need concrete types: format specs, the `.par()` write rules and unused variables.
6. **Lower.** Turn closures into environment structs, optionals into tags or nullable pointers, `match` into branches and fusable chains into loops.
7. **Emit.** Write one C file with `#line` directives, then call `gcc` or `clang`, which links it with the prebuilt C runtime and GMP.

**Choices**

- **Implementation language:** Nim. Variant objects and `case` suit ASTs and type passes, and Nim itself compiles to C, so its output is a working reference for closures, name mangling and unwinding.
- **C backend:** emit plain C and call a C compiler. No bindings are needed, the output is readable when debugging, and the C compiler handles the platform ABI, so FFI structs passed by value work in v1.
- **C compiler:** `gcc` or `clang` at `-O2`, using GNU C extensions freely: `__builtin_*_overflow` for checked arithmetic, `unsigned __int128` for `Mod(m)` multiplication and Barrett reduction, statement expressions and computed `goto`. Portability to compilers without these extensions is not a goal. The runtime is built once and linked in.
- **Avoiding C's undefined behavior.** Signed overflow is always checked or done in unsigned arithmetic, shift amounts are range-checked, and the C compiler runs with `-fwrapv -fno-strict-aliasing`. `#line` directives point C compiler errors, debuggers and sanitizers at the source file, and a debug build adds `-fsanitize=address,undefined`.
- **Runtime in C:** hash map, fast stdin, the allocator and garbage collector, and `setjmp`-based `try`, plus GMP for big numbers.
- **Lowering:** variables are C locals; closures are an environment struct plus a function pointer; records are structs behind pointers, and named tuples are structs by value.

**Milestones**

1. Ints, floats, functions, control flow, arrays and strings.
2. Inference with implicit generics and monomorphization.
3. Tuples, records, variant types and `match`, closures, maps, sets, uniform call syntax, optionals and `try`/`catch`.
4. The `read_` family, buffered output, formatting and derived printing, `dbg`, and the `test` command.
5. Imports, then the library in the language itself: iterators, graphs, grids and data structures.
6. `big`, `Mod`, `rat`, matrices and the solver.
7. FFI, then iterator fusion, then `.par()`, which builds on fusion.

## Open questions

**Before any compiler code,** rewrite 10 to 15 real Advent of Code and contest solutions in this syntax and note where it feels clumsy.
