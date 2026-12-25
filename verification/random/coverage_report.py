"""Merge per-seed cov.json files into one functional-coverage report.
usage: python3 coverage_report.py <random_out_dir> <report.txt>
"""
import glob
import json
import sys
from collections import Counter

out_dir, report = sys.argv[1], sys.argv[2]
mn, hz = Counter(), Counter()
instr = seeds = 0
for f in glob.glob(f"{out_dir}/seed_*/cov.json"):
    d = json.load(open(f))
    seeds += 1
    instr += d["instructions"]
    mn.update(d["mnemonics"])
    hz.update(d["hazards"])

RV32I = ["lui", "auipc", "jal", "jalr", "beq", "bne", "blt", "bge", "bltu", "bgeu", "lb", "lh", "lw", "lbu",
         "lhu", "sb", "sh", "sw", "addi", "slti", "sltiu", "xori", "ori", "andi", "slli", "srli", "srai", "add",
         "sub", "sll", "slt", "sltu", "xor", "srl", "sra", "or", "and", "fence"]
PRODUCERS = ["alu", "load", "lui", "auipc", "jal", "jalr"]
ROLES = ["alu_rs1", "alu_rs2", "load_addr", "store_addr", "store_data", "branch_rs1", "branch_rs2", "jalr_base"]

lines = [f"Seeds: {seeds}   instructions executed (Sail): {instr:,}", "", "== Instruction coverage (executions) =="]
missing_i = [m for m in RV32I if mn[m] == 0]
for m in RV32I:
    lines.append(f"  {m:<7}{mn[m]:>10,}")
lines.append(f"  -> {len(RV32I) - len(missing_i)}/{len(RV32I)} RV32I instructions hit"
             + (f"; never hit: {', '.join(missing_i)}" if missing_i else ""))

lines += ["", "== Hazard coverage: producer -> consumer @ distance (1 = back-to-back) =="]
# Not applicable: a JAL/JALR link value is a code address; storing to code would be
# self-modifying code, which this Harvard-style core (separate im/dm) does not support
# and which would make the core and Sail's unified memory diverge by design.
NA = {f"{p}->store_addr@{d}" for p in ("jal", "jalr") for d in (1, 2, 3)}
hit = total = 0
missing = []
for p in PRODUCERS:
    for r in ROLES:
        row = []
        for dist in (1, 2, 3):
            key = f"{p}->{r}@{dist}"
            n = hz[key]
            if key in NA:
                row.append(f"{'n/a':>8}")
                continue
            total += 1
            hit += n > 0
            if n == 0:
                missing.append(key)
            row.append(f"{n:>8,}")
        lines.append(f"  {p:>5} -> {r:<11}" + "".join(row))
lines.append(f"  -> {hit}/{total} bins hit")
if missing:
    lines.append("  never hit: " + ", ".join(missing))
open(report, "w").write("\n".join(lines) + "\n")
print("\n".join(lines[-3:]))
