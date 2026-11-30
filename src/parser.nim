import diag
import lexer
import ast
import span

type Parser* = object
  file*: SherFile
  tokens*: seq[Token]
  pos*: int
  sink*: DiagnosticSink

type ParseAbort = object of CatchableError

proc parseTokens*(parser: Parser, sink: DiagnosticSink): ASTNode =
  discard

proc parse*(tokens: seq[Token], file: SherFile, sink: DiagnosticSink): ASTNode =
  let parser = Parser(file: file, tokens: tokens, sink: sink, pos: 0)
  try:
    return parser.parseTokens(sink)
  except ParseAbort:
    discard # fail gracefully, sink already has errors 

proc peek(parser: Parser, n: int = 0): Token =
  if parser.pos + n >= parser.tokens.len:
    return parser.tokens[^1] # should be EOF

  return parser.tokens[parser.pos + n]

proc fail(parser: Parser, start: int, stop: int, message: string) {.noreturn.} =
  parser.sink.reportError(
    initSpan(parser.file.index, start, min(stop, parser.tokens.len)), message, @[], @[]
  )
  raise newException(ParseAbort, "")
