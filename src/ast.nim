import span
import std/strutils
import std/strformat

type OpKind* = enum
  opNeg = "-"
  opBitNot = "~"
  opNot = "not"
  opAdd = "+"
  opSub = "-"
  opMul = "*"
  opDiv = "/"
  opFloorDiv = "~/"
  opMod = "%"
  opPower = "**"
  opAnd = "and"
  opOr = "or"
  opBitAnd = "&"
  opBitOr = "|"
  opBitXor = "^"
  opLShift = "<<"
  opRShift = ">>"
  opEq = "=="
  opNeq = "!="
  opLt = "<"
  opLeq = "<="
  opGt = ">"
  opGeq = ">="
  opIs = "is"
  opIsNot = "is not"
  opIn = "in"
  opNotIn = "not in"
  opAt = "@"
  opBackslash = "\\"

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
    nameID*: ASTNode # ID node
    value*: ASTNode

  ASTKind* = enum
    # Leaves
    astBool = "bool"
    astByte = "byte"
    astInt = "int"
    astFloat = "float"
    astString = "string" # plain string
    astID = "id"
    astNull = "null"
    # Operators
    astUnary = "unary"
    astBinary = "binary"
    astRange = "range"
    astCompChain = "comp"
    # Postfix
    astCall = "call"
    astIndex = "index"
    astAccess = "access"
    astUnwrap = "unwrap"
    # Compound
    astTuple = "tuple"
    astArray = "array"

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
      start*: ASTNode
      stop*: ASTNode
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
      isView*: bool
    of astAccess:
      accessee*: ASTNode
      field*: Field
      isOptional*: bool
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
    return &"({node.kind} {node.boolVal})"
  of astByte:
    return &"({node.kind} {node.byteVal.int})"
  of astInt, astFloat:
    return &"({node.kind} {node.text})"
  of astString:
    return &"({node.kind} {escape(node.text)})"
  of astID:
    return &"({node.kind} {node.name})"
  of astNull:
    return &"({node.kind})"
  # Sequences
  of astTuple, astArray:
    if node.elements.len == 0:
      return &"({node.kind})"
    var s = &"({node.kind}\n"
    for e in node.elements:
      let body = e.dump(indent).applyIndent(indent)
      s &= body & "\n"
    s &= ")"
    return s
  of astUnary:
    let child = node.unaryOperand.dump(indent).applyIndent(indent)
    return &"({node.kind} {node.unaryOp}\n{child}\n)"
  of astUnwrap:
    let child = node.unwrapee.dump(indent).applyIndent(indent)
    return &"({node.kind}\n{child}\n)"
  of astBinary:
    let left = node.left.dump(indent).applyIndent(indent)
    let right = node.right.dump(indent).applyIndent(indent)
    return &"({node.kind} {node.binaryOp}\n{left}\n{right}\n)"
  of astRange:
    let op = if node.inclusive: "..=" else: ".."
    let start =
      if node.start != nil:
        node.start.dump(indent).applyIndent(indent)
      else:
        "_".applyIndent(indent)
    let stop =
      if node.stop != nil:
        node.stop.dump(indent).applyIndent(indent)
      else:
        "_".applyIndent(indent)
    return &"({node.kind} {op}\n{start}\n{stop}\n)"
  of astCompChain:
    let ops = node.compOps.join(",")
    var s = &"({node.kind} {ops}\n"
    for e in node.compOperands:
      let body = e.dump(indent).applyIndent(indent)
      s &= body & "\n"
    s &= ")"
    return s
  of astCall:
    var s = &"({node.kind}\n"
    s &= node.callee.dump(indent).applyIndent(indent) & "\n"
    for e in node.callArgs:
      if e.nameID == nil:
        s &= e.value.dump(indent).applyIndent(indent) & "\n"
      else:
        let v = e.value.dump(indent).applyIndent(indent)
        s &= (&"(arg {e.nameID.name}\n{v}\n)").applyIndent(indent) & "\n"
    s &= ")"
    return s
  of astIndex:
    var s = &"({node.kind}\n"
    s &= node.indexee.dump(indent).applyIndent(indent) & "\n"
    s &= node.index.dump(indent).applyIndent(indent) & "\n"
    s &= ")"
    return s
  of astAccess:
    let f =
      case node.field.kind
      of fldInt:
        $node.field.fieldIndex
      of fldID:
        $node.field.fieldName
    var s = &"({node.kind} {f}\n"
    s &= node.accessee.dump(indent).applyIndent(indent) & "\n)"
    return s
  # else:
  #   return "(unsupported node)"
