"""Compare the core's effect trace with the Sail reference trace, and collect coverage.

usage: python3 compare.py <sail.trace> <core.trace> <coverage_out.json>
exit 0 = traces identical, 1 = mismatch (first difference printed), 2 = parse problem
"""
import json
import re
import sys
from collections import Counter

sail_path, core_path, cov_path = sys.argv[1:4]

INSN = re.compile(r"^\[\d+\] \[\w+\]: 0x([0-9A-Fa-f]+) \(0x([0-9A-Fa-f]+)\) (\S+)\s*(.*?)\s{2,}")
INSN2 = re.compile(r"^\[\d+\] \[\w+\]: 0x([0-9A-Fa-f]+) \(0x([0-9A-Fa-f]+)\) (\S+)\s*(.*)$")
REGW = re.compile(r"^x(\d+) <- 0x([0-9A-Fa-f]+)")
MEMW = re.compile(r"^mem\[W,0x([0-9A-Fa-f]+)\] <- 0x([0-9A-Fa-f]+)")

LOADS = {"lb", "lh", "lw", "lbu", "lhu"}
STORES = {"sb", "sh", "sw"}
BRANCHES = {"beq", "bne", "blt", "bge", "bltu", "bgeu"}
R_OPS = {"add", "sub", "sll", "slt", "sltu", "xor", "srl", "sra", "or", "and"}
I_OPS = {"addi", "slti", "sltiu", "xori", "ori", "andi", "slli", "srli", "srai"}


def regs(s):
    return [int(x) for x in re.findall(r"\bx(\d+)\b", s)]


def classify(mn, ops):
    """-> (producer_class or None, rd, [(role, rs), ...])"""
    r = regs(ops)
    if mn in R_OPS:
        return "alu", r[0], [("alu_rs1", r[1]), ("alu_rs2", r[2])]
    if mn in I_OPS:
        return "alu", r[0], [("alu_rs1", r[1])]
    if mn in LOADS:
        return "load", r[0], [("load_addr", r[1])]
    if mn in STORES:
        return None, None, [("store_data", r[0]), ("store_addr", r[1])]
    if mn in BRANCHES:
        return None, None, [("branch_rs1", r[0]), ("branch_rs2", r[1])]
    if mn == "jalr":
        return "jalr", r[0], [("jalr_base", r[1])]
    if mn in ("lui", "auipc", "jal"):
        return mn, r[0], []
    return None, None, []


# ---------------- Sail reference: effects in program order + coverage ----------------
ref = []
mnem = Counter()
hazard = Counter()
last_write = {}            # reg -> (instr_index, producer_class)
pc = None
idx = 0
for line in open(sail_path, errors="replace"):
    line = line.rstrip("\n")
    m = INSN.match(line) or INSN2.match(line)
    if m:
        pc = int(m.group(1), 16)
        mn, ops = m.group(3), m.group(4)
        mnem[mn] += 1
        prod, rd, uses = classify(mn, ops)
        for role, rs in uses:
            if rs != 0 and rs in last_write:
                dist = idx - last_write[rs][0]
                if dist <= 3:
                    hazard[f"{last_write[rs][1]}->{role}@{dist}"] += 1
        if prod and rd:
            last_write[rd] = (idx, prod)
        idx += 1
        continue
    m = REGW.match(line)
    if m and pc is not None:
        rd = int(m.group(1))
        if rd != 0:
            ref.append(("R", pc, rd, int(m.group(2), 16)))
        continue
    m = MEMW.match(line)
    if m and pc is not None:
        nbytes = len(m.group(2)) // 2
        ref.append(("W", pc, int(m.group(1), 16), nbytes, int(m.group(2), 16)))

# ---------------- core trace ----------------
core = []
for line in open(core_path):
    p = line.split()
    if not p:
        continue
    if p[0] == "R":
        core.append(("R", int(p[1], 16), int(p[2][1:]), int(p[3], 16)))
    elif p[0] == "W":
        core.append(("W", int(p[1], 16), int(p[2], 16), int(p[3]), int(p[4], 16)))


def fmt(e):
    if e is None:
        return "<none>"
    if e[0] == "R":
        return f"pc=0x{e[1]:08x}  x{e[2]} <- 0x{e[3]:08x}"
    return f"pc=0x{e[1]:08x}  mem[0x{e[2]:08x}] ({e[3]}B) <- 0x{e[4]:0{2 * e[3]}x}"


# The core log ends at its first store to tohost; cut the reference at the same point.
if len(sys.argv) > 4:
    tohost = int(sys.argv[4], 16)
    for i, e in enumerate(ref):
        if e[0] == "W" and e[2] == tohost:
            ref = ref[:i + 1]
            break

json.dump({"instructions": idx, "mnemonics": dict(mnem), "hazards": dict(hazard),
           "ref_effects": len(ref), "core_effects": len(core)}, open(cov_path, "w"))

if not ref:
    print("PARSE_ERROR: no effects found in Sail trace"); sys.exit(2)
n = min(len(ref), len(core))
for i in range(n):
    if ref[i] != core[i]:
        print(f"MISMATCH at effect #{i} (of {len(ref)})")
        print(f"  sail : {fmt(ref[i])}")
        print(f"  core : {fmt(core[i])}")
        for j in range(max(0, i - 4), i):
            print(f"  prev : {fmt(ref[j])}")
        sys.exit(1)
if len(ref) != len(core):
    print(f"MISMATCH: length sail={len(ref)} core={len(core)}; next sail effect {fmt(ref[n] if n < len(ref) else None)},"
          f" next core effect {fmt(core[n] if n < len(core) else None)}")
    sys.exit(1)
print(f"MATCH {len(ref)} effects, {idx} instructions")
