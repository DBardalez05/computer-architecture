#!/usr/bin/env python3
"""A small RV32I assembler for our CPU.

Usage:
    python3 tools/assemble.py programs/blink.s build/blink

This writes build/blink0.txt ... build/blink3.txt, the four byte files that
memory.sv loads (file 0 holds the lowest byte of every instruction), and
build/blink.txt with one whole instruction per line, for reading.

The program starts at address 0x1000, where our PC starts.

What you can write:
    label:                      a name for the next instruction's address
    # comment                   everything after # is ignored
    .equ NAME, value            a named constant, e.g. .equ LEDS, -4
    .include "file"             paste another file here (path is relative
                                to the file that includes it)
    .word value                 a raw 32-bit word (.word 0 halts our CPU)
    every RV32I instruction     e.g. addi t0, t0, 1   lw a0, 8(sp)
    pseudo-instructions         nop, mv, li, not, neg, j, jr, ret, call,
                                beqz, bnez

Branch and jump targets can be a label (the usual way) or a number, which is
the byte offset from the current instruction (as in Brad's rv32i_test.s).
"""

import os
import sys

START_ADDRESS = 0x1000
MEMORY_WORDS = 1024             # instruction memory is 4 kB

# ---------------------------------------------------------------- registers

REGISTERS = {f"x{i}": i for i in range(32)}
ABI_NAMES = ["zero", "ra", "sp", "gp", "tp", "t0", "t1", "t2",
             "s0", "s1", "a0", "a1", "a2", "a3", "a4", "a5",
             "a6", "a7", "s2", "s3", "s4", "s5", "s6", "s7",
             "s8", "s9", "s10", "s11", "t3", "t4", "t5", "t6"]
for number, name in enumerate(ABI_NAMES):
    REGISTERS[name] = number
REGISTERS["fp"] = 8

# ------------------------------------------------------------- instructions

# R-type: name -> (funct7, funct3)
R_TYPE = {
    "add": (0b0000000, 0b000), "sub": (0b0100000, 0b000),
    "sll": (0b0000000, 0b001), "slt": (0b0000000, 0b010),
    "sltu": (0b0000000, 0b011), "xor": (0b0000000, 0b100),
    "srl": (0b0000000, 0b101), "sra": (0b0100000, 0b101),
    "or": (0b0000000, 0b110), "and": (0b0000000, 0b111),
}
# I-type arithmetic: name -> funct3
I_ARITH = {"addi": 0b000, "slti": 0b010, "sltiu": 0b011,
           "xori": 0b100, "ori": 0b110, "andi": 0b111}
# Shifts by a constant: name -> (funct7, funct3)
I_SHIFT = {"slli": (0b0000000, 0b001), "srli": (0b0000000, 0b101),
           "srai": (0b0100000, 0b101)}
LOADS = {"lb": 0b000, "lh": 0b001, "lw": 0b010, "lbu": 0b100, "lhu": 0b101}
STORES = {"sb": 0b000, "sh": 0b001, "sw": 0b010}
BRANCHES = {"beq": 0b000, "bne": 0b001, "blt": 0b100, "bge": 0b101,
            "bltu": 0b110, "bgeu": 0b111}

OP_R, OP_I, OP_LOAD, OP_STORE = 0b0110011, 0b0010011, 0b0000011, 0b0100011
OP_BRANCH, OP_LUI, OP_AUIPC = 0b1100011, 0b0110111, 0b0010111
OP_JAL, OP_JALR, OP_FENCE = 0b1101111, 0b1100111, 0b0001111


class AsmError(Exception):
    pass


# ------------------------------------------------------------ bit packing

def check_range(value, low, high, what):
    if not low <= value <= high:
        raise AsmError(f"{what} {value} is out of range ({low} to {high})")


def r_type(funct7, rs2, rs1, funct3, rd, opcode):
    return (funct7 << 25) | (rs2 << 20) | (rs1 << 15) | (funct3 << 12) | (rd << 7) | opcode


def i_type(imm, rs1, funct3, rd, opcode):
    check_range(imm, -2048, 2047, "immediate")
    return ((imm & 0xFFF) << 20) | (rs1 << 15) | (funct3 << 12) | (rd << 7) | opcode


def s_type(imm, rs2, rs1, funct3):
    check_range(imm, -2048, 2047, "offset")
    imm &= 0xFFF
    return ((imm >> 5) << 25) | (rs2 << 20) | (rs1 << 15) | (funct3 << 12) \
        | ((imm & 0x1F) << 7) | OP_STORE


def b_type(offset, rs2, rs1, funct3):
    check_range(offset, -4096, 4094, "branch offset")
    if offset % 2:
        raise AsmError("branch offset must be even")
    o = offset & 0x1FFF
    return (((o >> 12) & 1) << 31) | (((o >> 5) & 0x3F) << 25) | (rs2 << 20) \
        | (rs1 << 15) | (funct3 << 12) | (((o >> 1) & 0xF) << 8) \
        | (((o >> 11) & 1) << 7) | OP_BRANCH


def u_type(imm20, rd, opcode):
    check_range(imm20, -0x80000, 0xFFFFF, "upper immediate")
    return ((imm20 & 0xFFFFF) << 12) | (rd << 7) | opcode


def j_type(offset, rd):
    check_range(offset, -(1 << 20), (1 << 20) - 2, "jump offset")
    if offset % 2:
        raise AsmError("jump offset must be even")
    o = offset & 0x1FFFFF
    return (((o >> 20) & 1) << 31) | (((o >> 1) & 0x3FF) << 21) \
        | (((o >> 11) & 1) << 20) | (((o >> 12) & 0xFF) << 12) | (rd << 7) | OP_JAL


def split_li(value):
    """Split a 32-bit constant into lui and addi parts: value = upper<<12 + lower."""
    value &= 0xFFFFFFFF
    lower = value & 0xFFF
    if lower >= 0x800:          # addi sign-extends, so borrow one from the upper part
        lower -= 0x1000
    upper = ((value - lower) >> 12) & 0xFFFFF
    return upper, lower


# ------------------------------------------------------------ the assembler

class Assembler:
    def __init__(self):
        self.constants = {}     # .equ names
        self.labels = {}        # label -> address
        self.lines = []         # (address, mnemonic, operands, where) for pass 2

    # ---- reading operands

    def register(self, text):
        name = text.strip().lower()
        if name not in REGISTERS:
            raise AsmError(f"unknown register '{text}'")
        return REGISTERS[name]

    def number(self, text):
        """A number, a .equ constant, or a label address."""
        text = text.strip()
        negative = text.startswith("-")
        name = text[1:] if negative else text
        if name in self.constants:
            value = self.constants[name]
        elif name in self.labels:
            value = self.labels[name]
        else:
            try:
                value = int(name, 0)
            except ValueError:
                raise AsmError(f"'{text}' is not a number, constant or label")
        return -value if negative else value

    def target_offset(self, text, address):
        """Branch/jump target: a label (-> offset to it) or a byte offset."""
        text = text.strip()
        if text in self.labels:
            return self.labels[text] - address
        return self.number(text)

    def memory_operand(self, text):
        """'offset(reg)' -> (offset, reg). The offset may be left out."""
        text = text.strip()
        if not text.endswith(")") or "(" not in text:
            raise AsmError(f"expected offset(register), got '{text}'")
        offset_text, reg_text = text[:-1].split("(", 1)
        offset = self.number(offset_text) if offset_text.strip() else 0
        return offset, self.register(reg_text)

    # ---- pass 1: labels, constants and instruction sizes

    def size_of(self, mnemonic, operands):
        """How many 32-bit words this line becomes."""
        if mnemonic == "li":
            value = self.number(operands[1])
            return 1 if -2048 <= value <= 2047 else 2
        return 1

    def read_file(self, path, address):
        with open(path) as f:
            source = f.readlines()

        for line_number, raw in enumerate(source, start=1):
            where = f"{path}:{line_number}"
            line = raw.split("#", 1)[0].strip()

            # Labels (there may be an instruction after the colon)
            while ":" in line:
                label, line = line.split(":", 1)
                label, line = label.strip(), line.strip()
                if not label.replace("_", "").isalnum():
                    raise AsmError(f"{where}: bad label '{label}'")
                if label in self.labels:
                    raise AsmError(f"{where}: label '{label}' defined twice")
                self.labels[label] = address
            if not line:
                continue

            parts = line.split(None, 1)
            mnemonic = parts[0].lower()
            operands = [op.strip() for op in parts[1].split(",")] if len(parts) > 1 else []

            try:
                if mnemonic in (".text", ".globl", ".global", ".data", ".section"):
                    continue
                if mnemonic == ".equ":
                    self.constants[operands[0]] = self.number(operands[1])
                    continue
                if mnemonic == ".include":
                    included = os.path.join(os.path.dirname(path), operands[0].strip('"'))
                    address = self.read_file(included, address)
                    continue
                self.lines.append((address, mnemonic, operands, where))
                address += 4 * self.size_of(mnemonic, operands)
            except (AsmError, IndexError) as error:
                raise AsmError(f"{where}: {error or 'missing operand'}")
        return address

    # ---- pass 2: encoding

    def encode(self, address, m, ops):
        """Return the list of machine words for one line."""
        reg, num = self.register, self.number

        # Pseudo-instructions are rewritten as real ones
        if m == "nop":
            return self.encode(address, "addi", ["x0", "x0", "0"])
        if m == "mv":
            return self.encode(address, "addi", [ops[0], ops[1], "0"])
        if m == "not":
            return self.encode(address, "xori", [ops[0], ops[1], "-1"])
        if m == "neg":
            return self.encode(address, "sub", [ops[0], "x0", ops[1]])
        if m == "j":
            return self.encode(address, "jal", ["x0", ops[0]])
        if m == "call":
            return self.encode(address, "jal", ["ra", ops[0]])
        if m == "jr":
            return self.encode(address, "jalr", ["x0", f"0({ops[0]})"])
        if m == "ret":
            return self.encode(address, "jalr", ["x0", "0(ra)"])
        if m == "beqz":
            return self.encode(address, "beq", [ops[0], "x0", ops[1]])
        if m == "bnez":
            return self.encode(address, "bne", [ops[0], "x0", ops[1]])
        if m == "li":
            value = num(ops[1])
            if -2048 <= value <= 2047:
                return self.encode(address, "addi", [ops[0], "x0", str(value)])
            upper, lower = split_li(value)
            return [u_type(upper, reg(ops[0]), OP_LUI),
                    i_type(lower, reg(ops[0]), 0b000, reg(ops[0]), OP_I)]

        # Real instructions
        if m == ".word":
            return [num(ops[0]) & 0xFFFFFFFF]
        if m in R_TYPE:
            funct7, funct3 = R_TYPE[m]
            return [r_type(funct7, reg(ops[2]), reg(ops[1]), funct3, reg(ops[0]), OP_R)]
        if m in I_ARITH:
            return [i_type(num(ops[2]), reg(ops[1]), I_ARITH[m], reg(ops[0]), OP_I)]
        if m in I_SHIFT:
            funct7, funct3 = I_SHIFT[m]
            shamt = num(ops[2])
            check_range(shamt, 0, 31, "shift amount")
            return [r_type(funct7, shamt, reg(ops[1]), funct3, reg(ops[0]), OP_I)]
        if m in LOADS:
            offset, rs1 = self.memory_operand(ops[1])
            return [i_type(offset, rs1, LOADS[m], reg(ops[0]), OP_LOAD)]
        if m in STORES:
            offset, rs1 = self.memory_operand(ops[1])
            return [s_type(offset, reg(ops[0]), rs1, STORES[m])]
        if m in BRANCHES:
            offset = self.target_offset(ops[2], address)
            return [b_type(offset, reg(ops[1]), reg(ops[0]), BRANCHES[m])]
        if m == "lui":
            return [u_type(num(ops[1]), reg(ops[0]), OP_LUI)]
        if m == "auipc":
            return [u_type(num(ops[1]), reg(ops[0]), OP_AUIPC)]
        if m == "jal":
            if len(ops) == 1:                       # "jal label" means rd = ra
                ops = ["ra", ops[0]]
            return [j_type(self.target_offset(ops[1], address), reg(ops[0]))]
        if m == "jalr":
            if len(ops) == 1:                       # "jalr rs1"
                return [i_type(0, reg(ops[0]), 0b000, REGISTERS["ra"], OP_JALR)]
            if len(ops) == 3:                       # "jalr rd, rs1, offset"
                return [i_type(num(ops[2]), reg(ops[1]), 0b000, reg(ops[0]), OP_JALR)]
            offset, rs1 = self.memory_operand(ops[1])
            return [i_type(offset, rs1, 0b000, reg(ops[0]), OP_JALR)]
        if m == "fence":
            return [0x0FF0000F]                     # fence iorw, iorw
        raise AsmError(f"unknown instruction '{m}'")

    def assemble(self, path):
        self.read_file(path, START_ADDRESS)
        words = []
        for address, mnemonic, operands, where in self.lines:
            try:
                words.extend(self.encode(address, mnemonic, operands))
            except (AsmError, IndexError) as error:
                raise AsmError(f"{where}: {error or 'missing operand'}")
        if len(words) > MEMORY_WORDS:
            raise AsmError(f"program is {len(words)} words, memory holds {MEMORY_WORDS}")
        return words


def write_output(words, prefix):
    os.makedirs(os.path.dirname(prefix) or ".", exist_ok=True)
    # Fill the rest of memory with 0 (an invalid instruction: the CPU halts)
    padded = words + [0] * (MEMORY_WORDS - len(words))

    with open(prefix + ".txt", "w") as f:
        f.writelines(f"{word:08x}\n" for word in words)
    for byte in range(4):
        with open(f"{prefix}{byte}.txt", "w") as f:
            f.writelines(f"{(word >> (8 * byte)) & 0xFF:02x}\n" for word in padded)


def main():
    if len(sys.argv) != 3:
        print(__doc__)
        sys.exit(1)
    source, prefix = sys.argv[1], sys.argv[2]
    try:
        words = Assembler().assemble(source)
    except (AsmError, OSError) as error:
        print(f"error: {error}", file=sys.stderr)
        sys.exit(1)
    write_output(words, prefix)
    print(f"{source}: {len(words)} instructions -> {prefix}0.txt ... {prefix}3.txt")


if __name__ == "__main__":
    main()
