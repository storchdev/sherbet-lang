import diag
import span
import std/strutils
import std/strformat

type OpKind* = enum
  opNeg
  opBitNot
  opNot
  opAdd
  opSub
  opMul
  opDiv
  opFloorDiv
  opMod
  opPower
  opAnd
  opOr
  opBitAnd
  opBitOr
  opBitXor
  opLShift
  opRShift
  opEq
  opNeq
  opLt
  opLeq
  opGt
  opGeq
  opIs
  opIsNot
  opIn
  opNotIn

type
  FieldKind* = enum
    fldID
    fldInt

  Field* = object
    case kind*: FieldKind
    of fldID: fieldName*: string
    of fldInt: fieldIndex*: int

type
  CallArg* = object
    name*: ASTNode # ID node
    value*: ASTNode

  ASTKind* = enum
    # Leaves
    astBool
    astByte
    astInt
    astFloat
    astString # plain string
    astID
    astNull
    # Operators
    astUnary
    astBinary
    astRange
    astCompChain
    # Postfix
    astCall
    astIndex
    astAccess
    astUnwrap
    # Compound
    astTuple
    astArray

  ASTNode* = ref object
    id*: int
    span*: Span
    case kind*: ASTKind
    of astNull: discard
    of astInt, astFloat, astString: text*: string
    of astByte: byteVal*: uint8
    of astBool: boolVal*: bool
    of astID: name*: string
    of astUnary:
      unaryOp*: OpKind
      unaryOperand*: ASTNode
    of astBinary:
      binaryOp*: OpKind
      left*: ASTNode
      right*: ASTNode
    of astRange:
      rangeStart*: ASTNode
      rangeEnd*: ASTNode
      inclusive*: bool
    of astCompChain:
      compOps*: seq[OpKind]
      compOperands*: seq[ASTNode]
    of astCall:
      callee*: ASTNode
      callArgs*: seq[CallArg]
    of astIndex:
      indexee*: ASTNode
      index*: ASTNode
    of astAccess:
      accessee*: ASTNode
      field*: Field
    of astUnwrap:
      unwrapee*: ASTNode
    of astTuple, astArray:
      elements*: seq[ASTNode]

proc applyIndent(str: string, indent: int): string =
  let tab = " ".repeat(indent)
  return tab & str.replace("\n", "\n" & tab)

proc dump*(node: ASTNode, indent: int = 2): string =
  # Leaves
  case node.kind
  of astBool:
    return &"(bool {node.boolVal})"
  of astByte:
    return &"(byte {node.byteVal.int})"
  of astInt:
    return &"(int {node.text})"
  of astFloat:
    return &"(float {node.text})"
  of astString:
    return &"(string {escape(node.text)})"
  of astID:
    return &"(id {node.name})"
  of astNull:
    return &"(null)"
  # Sequences
  of astTuple:
    var s = "(tuple\n"
    for i, e in node.elements:
      let body = e.dump(indent).applyIndent(indent)
      s &= body & "\n"
    s &= ")"
    return s
  of astArray:
    var s = "(array \n"
    for i, e in node.elements:
      let body = e.dump(indent).applyIndent(indent)
      s &= body & "\n"
    s &= ")"
    return s
  else:
    return "(unsupported node)"
