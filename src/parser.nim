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

## Pratt parser (forward decl)
proc parseExpr(parser: Parser, minBp: int = 0): ASTNode

proc parsePrefix(parser: Parser): ASTNode =
  let tok = parser.advance()
  var node: ASTNode = nil

  case tok.kind
  of tkInt:
    node = ASTNode(kind: astInt, text: tok.text)
  of tkFloat:
    node = ASTNode(kind: astFloat, text: tok.text)
  of tkString:
    node = ASTNode(kind: astString, text: tok.text)
  of tkByte:
    node = ASTNode(kind: astByte, byteVal: tok.byteVal)
  of tkTrue:
    node = ASTNode(kind: astBool, boolVal: true)
  of tkFalse:
    node = ASTNode(kind: astBool, boolVal: false)
  of tkNull:
    node = ASTNode(kind: astNull)
  of tkID:
    node = ASTNode(kind: astID, name: tok.text)
  else:
    discard

  if node != nil:
    return parser.finishNode(node, startSpan = tok.span)

  if tok.kind in prefixTable:
    let op = prefixTable[tok.kind]
    let operand = parser.parseExpr(tok.kind.getPrefixBp())
    node = ASTNode(kind: astUnary, unaryOp: op, unaryOperand: operand)
    return parser.finishNode(node, startSpan = tok.span)

  case tok.kind
  of tkLParen:
    if parser.peek().kind == tkRParen:
      discard parser.advance()
      node = ASTNode(kind: astTuple, elements: @[])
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

    node = ASTNode(kind: astTuple, elements: elements)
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

    node = ASTNode(kind: astArray, elements: elements)
    return parser.finishNode(node, startSpan = tok.span)
  else:
    discard

  parser.fail(tok, "expected expression")

proc parseInfix(parser: Parser, leftNode: ASTNode, lbp: int): ASTNode =
  return ASTNode()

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
  discard

proc parse*(tokens: seq[Token], file: SherFile, sink: DiagnosticSink): ASTNode =
  let parser = Parser(file: file, tokens: tokens, sink: sink, pos: 0)
  try:
    return parser.parseTokens()
  except ParseAbort:
    discard # fail gracefully, sink already has errors 
