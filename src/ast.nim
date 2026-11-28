import diag
import lexer
import span
import std/strformat
import std/options

type OpKind* = enum
  opMinus
  opNeg
  opNot
  opAdd
  opSub
  opMul
  opDiv
  opFloorDiv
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
  opRange

type
  FieldKind* = enum
    fldID
    fldInt

  Field* = object
    case kind*: FieldKind
    of fldID: fieldName*: string
    of fldInt: fieldIndex*: int

type
  ASTKind* = enum
    # Leaves
    astBool
    astByte
    astInt
    astFloat
    astString # plain string
    astID
    # Operators (unary)
    astMinus
    astNeg
    astNot
    # operators (binary)
    astAdd
    astSub
    astMul
    astDiv
    astFloorDiv
    astPower
    astAnd
    astOr
    astBitAnd
    astBitOr
    astBitXor
    astLShift
    astRShift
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
    case kind*: ASTKind
    of astInt, astFloat, astString: text*: string
    of astByte: byteVal*: uint8
    of astBool: boolVal*: bool
    of astID: name*: string
    of astMinus, astNeg, astNot:
      unaryOp*: OpKind
      unaryOperand*: ASTNode
    of astAdd, astSub, astMul, astDiv, astFloorDiv, astPower, astAnd, astOr, astBitAnd,
        astBitOr, astBitXor, astLShift, astRShift:
      binaryOp*: OpKind
      left*: ASTNode
      right*: ASTNode
    of astRange:
      rangeStart*: Option[ASTNode]
      rangeEnd*: Option[ASTNode]
      inclusive*: bool
    of astCompChain:
      compOps*: seq[OpKind]
      compOperands*: seq[ASTNode]
    of astCall:
      callee*: ASTNode
      callArgs*: seq[ASTNode]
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

proc dump*(nodes: seq[ASTNode]): string =
  # TODO
  discard
