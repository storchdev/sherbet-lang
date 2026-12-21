import diag
import lexer
import ast
import span
import strformat
import std/tables

type Parser* = ref object
  file*: SherFile
  tokens*: seq[Token]
  pos*: int
  nodeCount*: int
  sink*: DiagnosticSink

type ParseAbort = object of CatchableError

proc peek(parser: Parser, n: int = 0): Token =
  if parser.pos + n >= parser.tokens.len:
    return parser.tokens[^1] # should be EOF

  return parser.tokens[parser.pos + n]

proc fail(
    parser: Parser, startToken: Token, stopToken: Token, message: string
) {.noreturn.} =
  parser.sink.reportError(
    initSpan(parser.file.index, startToken.span.start, stopToken.span.stop),
    message,
    @[],
    @[],
  )
  raise newException(ParseAbort, "")

proc fail(parser: Parser, token: Token, message: string) {.noreturn.} =
  parser.fail(token, token, message)

proc advance(parser: Parser): Token =
  result = parser.peek()
  if result.kind != tkEOF:
    parser.pos += 1

proc expect(parser: Parser, tk: TokenKind): Token =
  let tok = parser.peek()
  if tok.kind != tk:
    parser.fail(tok, tok, &"expected token '{tk}', found '{tok.kind}'")
  return parser.advance()

proc finishNode(parser: Parser, node: ASTNode, startSpan: Span): ASTNode =
  node.id = parser.nodeCount + 1
  parser.nodeCount += 1

  assert parser.pos > 0
  let stopToken = parser.tokens[parser.pos - 1]
  node.span = initSpan(parser.file.index, startSpan.start, stopToken.span.stop)
  return node

## Binding powers for unary prefix ops
proc getPrefixBp(tk: TokenKind): int =
  case tk
  of tkMinus, tkTilde: 110
  of tkNot: 30
  else: 0

## Infix binding powers
proc getLbp(tk: TokenKind, lookahead: TokenKind): int =
  case tk
  of tkOr:
    return 10
  of tkAnd:
    return 20
  of tkNot:
    if lookahead == tkIn:
      return 30
    else:
      return 0
  of tkEq, tkNeq, tkLt, tkGt, tkLeq, tkGeq, tkIn, tkIs:
    return 30
  of tkRange, tkRangeEq:
    return 40
  of tkPipe:
    return 50
  of tkCaret:
    return 60
  of tkAmp:
    return 70
  of tkLShift, tkRShift:
    return 80
  of tkPlus, tkMinus:
    return 90
  of tkMul, tkDiv, tkFloorDiv, tkMod, tkAt, tkBackslash:
    return 100
  of tkPower:
    return 120
  of tkDot, tkLParen, tkLBracket, tkDotBracket, tkBang, tkQuestionDot:
    return 130
  else:
    return 0

const prefixTable = {tkMinus: opNeg, tkTilde: opBitNot, tkNot: opNot}.toTable
const exprStarts = {
  tkInt, tkByte, tkFloat, tkString, tkTrue, tkFalse, tkID, tkLParen, tkMinus,
  tkLBracket, tkTilde, tkNot, tkNull,
}

## Pratt parser (forward decl)
proc parseExpr(parser: Parser, minBp: int = 0): ASTNode

proc parsePrefix(parser: Parser): ASTNode =
  let tok = parser.advance()

  let node =
    case tok.kind
    of tkInt:
      ASTNode(kind: astInt, text: tok.text)
    of tkFloat:
      ASTNode(kind: astFloat, text: tok.text)
    of tkString:
      ASTNode(kind: astString, text: tok.text)
    of tkByte:
      ASTNode(kind: astByte, byteVal: tok.byteVal)
    of tkTrue:
      ASTNode(kind: astBool, boolVal: true)
    of tkFalse:
      ASTNode(kind: astBool, boolVal: false)
    of tkNull:
      ASTNode(kind: astNull)
    of tkID:
      ASTNode(kind: astID, name: tok.text)
    else:
      nil

  if node != nil:
    return parser.finishNode(node, startSpan = tok.span)

  if tok.kind in prefixTable:
    let op = prefixTable[tok.kind]
    let operand = parser.parseExpr(tok.kind.getPrefixBp())
    let node = ASTNode(kind: astUnary, unaryOp: op, unaryOperand: operand)
    return parser.finishNode(node, startSpan = tok.span)

  case tok.kind
  of tkLParen:
    if parser.peek().kind == tkRParen:
      discard parser.advance()
      let node = ASTNode(kind: astTuple, elements: @[])
      return parser.finishNode(node, startSpan = tok.span)

    let firstEl = parser.parseExpr(0) # advances to after the expr
    if parser.peek().kind == tkRParen:
      discard parser.advance()
      return firstEl # (firstEl) = firstEl

    var elements = @[firstEl]

    # spec currently doesnt allow single element tuples but I think they should be allowed anyway
    while true:
      if parser.peek().kind == tkRParen:
        break
      discard parser.expect(tkComma)
      if parser.peek().kind == tkRParen:
        break
      let el = parser.parseExpr(0)
      elements.add(el)

    discard parser.expect(tkRParen)

    let node = ASTNode(kind: astTuple, elements: elements)
    return parser.finishNode(node, startSpan = tok.span)
  of tkLBracket:
    var elements: seq[ASTNode] = @[]

    # array loop is a bit different so it's simpler, dont need to handle single element special case
    while true:
      if parser.peek().kind == tkRBracket:
        break
      let el = parser.parseExpr(0)
      elements.add(el)
      if parser.peek().kind == tkRBracket:
        break
      discard parser.expect(tkComma)

    discard parser.expect(tkRBracket)

    let node = ASTNode(kind: astArray, elements: elements)
    return parser.finishNode(node, startSpan = tok.span)
  # These ranges are missing a start, could be missing a stop
  of tkRange, tkRangeEq:
    let rangeStop: ASTNode =
      # currently at the token after .. or ..=
      if parser.peek().kind in exprStarts:
        parser.parseExpr(tkRange.getLbp(tkEOF) + 1)
      else:
        nil
    # peek after the current range node for chaining
    if parser.peek().kind in {tkRange, tkRangeEq}:
      parser.fail(
        parser.peek(), "ranges don't chain; use parentheses instead like (a..b)..c"
      )
    let node = ASTNode(
      kind: astRange, start: nil, stop: rangeStop, inclusive: tok.kind == tkRangeEq
    )
    return parser.finishNode(node, startSpan = tok.span)
  else:
    discard

  parser.fail(tok, "expected expression")

const infixTable = {
  tkOr: opOr,
  tkAnd: opAnd,
  tkEq: opEq,
  tkNeq: opNeq,
  tkLt: opLt,
  tkGt: opGt,
  tkLeq: opLeq,
  tkGeq: opGeq,
  tkIn: opIn,
  tkIs: opIs,
  tkPipe: opBitOr,
  tkCaret: opBitXor,
  tkAmp: opBitAnd,
  tkLShift: opLShift,
  tkRShift: opRShift,
  tkPlus: opAdd,
  tkMinus: opSub,
  tkMul: opMul,
  tkDiv: opDiv,
  tkFloorDiv: opFloorDiv,
  tkMod: opMod,
  tkAt: opAt,
  tkBackslash: opBackslash,
  tkPower: opPower,
}.toTable

const compTokens = {tkEq, tkNeq, tkLt, tkGt, tkLeq, tkGeq, tkIn, tkIs, tkNot}

## Returns the AST rooted by the infix op the parser is currently on
proc parseInfix(parser: Parser, left: ASTNode, lbp: int): ASTNode =
  # lbp is for the current (first op)

  let tok = parser.peek()

  if tok.kind in compTokens:
    var compOperands: seq[ASTNode] = @[left]
    var compOps: seq[OpKind] = @[]
    # comp chain loop
    # first op is already checked but it's cleaner
    while true:
      let t = parser.peek()
      if t.kind notin compTokens:
        break

      discard parser.advance()
      # handle multi-token ops
      let op =
        case t.kind
        of tkIs:
          if parser.peek().kind == tkNot:
            discard parser.advance()
            opIsNot
          else:
            opIs
        of tkNot:
          # `not` by itself is not an infix, so expect a `in` after
          discard parser.expect(tkIn)
          opNotIn
        else:
          infixTable[t.kind]

      compOps.add(op)
      # use tkEq power as a proxy for all comp ops
      compOperands.add(parser.parseExpr(tkEq.getLbp(tkEOF) + 1))

    if compOps.len > 1:
      for o in compOps:
        if o in {opIs, opIsNot}:
          parser.fail(tok, &"`{o}` not allowed in comparison chains")

    let node = ASTNode(kind: astCompChain, compOps: compOps, compOperands: compOperands)
    return parser.finishNode(node, left.span)

  discard parser.advance()

  case tok.kind
  # These ranges have a start, could be missing a stop
  of tkRange, tkRangeEq:
    let rangeStop: ASTNode =
      if parser.peek().kind in exprStarts:
        parser.parseExpr(lbp + 1) # lbp = tkRange.getLbp(tkEOF) = 40
      else:
        nil
    # peek after the current range node for chaining
    if parser.peek().kind in {tkRange, tkRangeEq}:
      parser.fail(
        parser.peek(), "ranges don't chain; use parentheses instead like (a..b)..c"
      )
    let node = ASTNode(
      kind: astRange, start: left, stop: rangeStop, inclusive: tok.kind == tkRangeEq
    )
    return parser.finishNode(node, startSpan = left.span)
  else:
    let op = infixTable[tok.kind]
    let rbp =
      if tok.kind == tkPower:
        110
      else:
        tok.kind.getLbp(tkEOF) + 1
    let right = parser.parseExpr(rbp)
    let node = ASTNode(kind: astBinary, binaryOp: op, left: left, right: right)
    return parser.finishNode(node, left.span)

## Pratt parser
proc parseExpr(parser: Parser, minBp: int = 0): ASTNode =
  var left = parser.parsePrefix()
  while true:
    let tok = parser.peek()
    let lbp = tok.kind.getLbp(parser.peek(1).kind)
    if lbp == 0 or lbp < minBp:
      break
    left = parser.parseInfix(left, lbp)
  return left

proc parseTokens*(parser: Parser): ASTNode =
  # only support expression parsing for now, rdp is later
  result = parser.parseExpr()
  # make sure we parse everything
  discard parser.expect(tkEOF)

proc parse*(tokens: seq[Token], file: SherFile, sink: DiagnosticSink): ASTNode =
  let parser = Parser(file: file, tokens: tokens, sink: sink, pos: 0)
  try:
    return parser.parseTokens()
  except ParseAbort:
    discard # fail gracefully, sink already has errors 
