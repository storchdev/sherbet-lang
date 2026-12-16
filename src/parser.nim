import diag
import lexer
import ast
import span
import strformat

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

proc parseTokens*(parser: Parser): ASTNode =
  discard

proc parse*(tokens: seq[Token], file: SherFile, sink: DiagnosticSink): ASTNode =
  let parser = Parser(file: file, tokens: tokens, sink: sink, pos: 0)
  try:
    return parser.parseTokens()
  except ParseAbort:
    discard # fail gracefully, sink already has errors 
