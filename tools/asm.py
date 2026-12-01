#!/usr/bin/env python3
"""Minimal RV32I assembler for the Programmable Protocol Emulator ASIC."""
import re, sys, pathlib

REGS = {f"x{i}": i for i in range(32)}
REGS.update({
    "zero": 0, "ra": 1, "sp": 2, "gp": 3, "tp": 4,
    "t0": 5, "t1": 6, "t2": 7, "s0": 8, "fp": 8, "s1": 9,
    "a0": 10, "a1": 11, "a2": 12, "a3": 13, "a4": 14, "a5": 15, "a6": 16, "a7": 17,
    "s2": 18, "s3": 19, "s4": 20, "s5": 21, "s6": 22, "s7": 23, "s8": 24, "s9": 25,
    "s10": 26, "s11": 27, "t3": 28, "t4": 29, "t5": 30, "t6": 31,
})

R_OPS = {
    "add": (0x0, 0x00), "sub": (0x0, 0x20), "sll": (0x1, 0x00),
    "slt": (0x2, 0x00), "sltu": (0x3, 0x00), "xor": (0x4, 0x00),
    "srl": (0x5, 0x00), "sra": (0x5, 0x20), "or":  (0x6, 0x00), "and": (0x7, 0x00),
}
I_OPS = {"addi": 0x0, "slti": 0x2, "sltiu": 0x3, "xori": 0x4, "ori": 0x6, "andi": 0x7}
S_OPS = {"slli": (0x1, 0x00), "srli": (0x5, 0x00), "srai": (0x5, 0x20)}
B_OPS = {"beq": 0x0, "bne": 0x1, "blt": 0x4, "bge": 0x5, "bltu": 0x6, "bgeu": 0x7}

def reg(tok):
    t = tok.strip().lower()
    if t not in REGS:
        raise ValueError(f"Unknown register: {tok}")
    return REGS[t]

def num(tok):
    return int(tok.strip(), 0)

def assemble_text(text):
    items = []
    labels = {}
    pc = 0
    for raw in text.splitlines():
        line = re.sub(r'[;#].*$', '', raw).strip()
        if not line:
            continue
        while ':' in line:
            lbl, line = line.split(':', 1)
            labels[lbl.strip()] = pc
            line = line.strip()
        if not line:
            continue
        parts = [p.strip() for p in re.split(r'[,\s]+', line, maxsplit=1)]
        op = parts[0].lower()
        args = [a.strip() for a in parts[1].split(',')] if len(parts) > 1 else []
        if op == "li":
            val = num(args[1])
            if -2048 <= val <= 2047:
                items.append((pc, "addi", [args[0], "x0", str(val)]))
                pc += 4
            else:
                hi = ((val + 0x800) >> 12) & 0xFFFFF
                hi_s = hi - 0x100000 if (hi & 0x80000) else hi
                lo = val - (hi_s << 12)
                items.append((pc, "lui", [args[0], hex(hi)]))
                items.append((pc + 4, "addi", [args[0], args[0], str(lo)]))
                pc += 8
        elif op == "nop":
            items.append((pc, "addi", ["x0", "x0", "0"]))
            pc += 4
        elif op == "mv":
            items.append((pc, "addi", [args[0], args[1], "0"]))
            pc += 4
        elif op == "j":
            items.append((pc, "jal", ["x0", args[0]]))
            pc += 4
        elif op == "ret":
            items.append((pc, "jalr", ["x0", "0(x1)"]))
            pc += 4
        else:
            items.append((pc, op, args))
            pc += 4

    words = []
    for pc, op, args in items:
        if op in R_OPS:
            f3, f7 = R_OPS[op]
            rd, rs1, rs2 = reg(args[0]), reg(args[1]), reg(args[2])
            w = (f7 << 25) | (rs2 << 20) | (rs1 << 15) | (f3 << 12) | (rd << 7) | 0x33
        elif op in I_OPS:
            f3 = I_OPS[op]
            rd, rs1, imm = reg(args[0]), reg(args[1]), num(args[2]) & 0xFFF
            w = (imm << 20) | (rs1 << 15) | (f3 << 12) | (rd << 7) | 0x13
        elif op in S_OPS:
            f3, f7 = S_OPS[op]
            rd, rs1, sh = reg(args[0]), reg(args[1]), num(args[2]) & 0x1F
            w = (f7 << 25) | (sh << 20) | (rs1 << 15) | (f3 << 12) | (rd << 7) | 0x13
        elif op == "lw":
            rd = reg(args[0])
            m = re.match(r'^(-?\w+)\((\w+)\)$', args[1])
            imm, rs1 = num(m.group(1)) & 0xFFF, reg(m.group(2))
            w = (imm << 20) | (rs1 << 15) | (0x2 << 12) | (rd << 7) | 0x03
        elif op == "sw":
            rs2 = reg(args[0])
            m = re.match(r'^(-?\w+)\((\w+)\)$', args[1])
            imm, rs1 = num(m.group(1)) & 0xFFF, reg(m.group(2))
            w = (((imm >> 5) & 0x7F) << 25) | (rs2 << 20) | (rs1 << 15) | (0x2 << 12) | ((imm & 0x1F) << 7) | 0x23
        elif op in B_OPS:
            f3 = B_OPS[op]
            rs1, rs2 = reg(args[0]), reg(args[1])
            off = labels[args[2]] - pc if args[2] in labels else num(args[2])
            w = (((off >> 12) & 1) << 31) | (((off >> 5) & 0x3F) << 25) | (rs2 << 20) | (rs1 << 15) | (f3 << 12) | (((off >> 1) & 0xF) << 8) | (((off >> 11) & 1) << 7) | 0x63
        elif op == "lui":
            rd, imm = reg(args[0]), num(args[1]) & 0xFFFFF
            w = (imm << 12) | (rd << 7) | 0x37
        elif op == "auipc":
            rd, imm = reg(args[0]), num(args[1]) & 0xFFFFF
            w = (imm << 12) | (rd << 7) | 0x17
        elif op == "jal":
            rd = reg(args[0])
            off = labels[args[1]] - pc if args[1] in labels else num(args[1])
            w = (((off >> 20) & 1) << 31) | (((off >> 1) & 0x3FF) << 21) | (((off >> 11) & 1) << 20) | (((off >> 12) & 0xFF) << 12) | (rd << 7) | 0x6F
        elif op == "jalr":
            rd = reg(args[0])
            m = re.match(r'^(-?\w+)\((\w+)\)$', args[1])
            imm, rs1 = num(m.group(1)) & 0xFFF, reg(m.group(2))
            w = (imm << 20) | (rs1 << 15) | (rd << 7) | 0x67
        else:
            raise ValueError(f"Unsupported instruction: {op}")
        words.append(w & 0xFFFFFFFF)
    return words

if __name__ == "__main__":
    src = pathlib.Path(sys.argv[1]).read_text()
    for w in assemble_text(src):
        print(f"{w:08x}")
