"""Self-checking DOTPROD program generator (custom-0, opcode 0001011, R-type).
rd = sum_{k=0..3} signed(rs1.byte[k]) * signed(rs2.byte[k])
usage: python3 dotprod_gen.py <seed> <n_cases> <out.S>
Any wrong result jumps to `fail` (tohost = 3 + 2*case_number); all correct -> tohost = 1.
"""
import random
import sys

seed, n, out = int(sys.argv[1]), int(sys.argv[2]), sys.argv[3]
rng = random.Random(seed)
EDGE_BYTES = [0x00, 0x01, 0xFF, 0x7F, 0x80, 0x81, 0x7E, 0x55, 0xAA]


def sb(x):
    return x - 256 if x & 0x80 else x


def dot(a, b):
    s = sum(sb((a >> (8 * k)) & 0xFF) * sb((b >> (8 * k)) & 0xFF) for k in range(4))
    return s & 0xFFFFFFFF


def word():
    if rng.random() < 0.4:
        return sum(rng.choice(EDGE_BYTES) << (8 * k) for k in range(4))
    return rng.getrandbits(32)


L = [".section .text.init", ".globl _start", "_start:", "    la x31, data"]
data = []
case = 0


def dp(rd, rs1, rs2):
    L.append(f"    .insn r 0x0B, 0, 0, x{rd}, x{rs1}, x{rs2}")


def check(rd, value):
    global case
    case += 1
    L.append(f"    li x29, 0x{value:08x}")
    L.append(f"    li x28, {case}")             # case number, reported on failure
    L.append(f"    bne x{rd}, x29, fail")


for i in range(n):
    a, b = word(), word()
    kind = rng.randrange(6)
    if kind == 0:      # operands from li (lui+addi) right before; result checked immediately
        L += [f"    li x5, 0x{a:08x}", f"    li x6, 0x{b:08x}"]
        dp(7, 5, 6); check(7, dot(a, b))
    elif kind == 1:    # operands loaded from memory just before (load-use into DOTPROD)
        off = 4 * len(data); data += [a, b]
        L += [f"    lw x5, {off}(x31)", f"    lw x6, {off + 4}(x31)"]
        dp(7, 5, 6); check(7, dot(a, b))
    elif kind == 2:    # chain: result of one DOTPROD is an operand of the next
        c = word()
        L += [f"    li x5, 0x{a:08x}", f"    li x6, 0x{b:08x}", f"    li x8, 0x{c:08x}"]
        dp(7, 5, 6); dp(9, 7, 8); check(9, dot(dot(a, b), c))
    elif kind == 3:    # result stored and reloaded (store-data forwarding of DOTPROD result)
        off = 4 * len(data); data += [0, 0]
        L += [f"    li x5, 0x{a:08x}", f"    li x6, 0x{b:08x}"]
        dp(7, 5, 6)
        L += [f"    sw x7, {off}(x31)", f"    lw x10, {off}(x31)"]
        check(10, dot(a, b))
    elif kind == 4:    # same register for both operands, and rd == rs1
        L += [f"    li x5, 0x{a:08x}"]
        dp(5, 5, 5); check(5, dot(a, a))
    else:              # x0 as operand / destination
        L += [f"    li x6, 0x{b:08x}"]
        dp(7, 0, 6); check(7, 0)
        dp(0, 6, 6)
        L += ["    mv x11, x0"]; check(11, 0)

L += ["    li x1, 1", "    j finish",
      "fail:", "    slli x1, x28, 1", "    addi x1, x1, 3",
      "finish:", "    la x30, tohost", "    sw x1, 0(x30)", "    sw x0, 4(x30)",
      "spin:", "    j spin",
      ".section .data", ".balign 16", "data:"] + [f"    .word 0x{w:08x}" for w in data] + [
      "    .word 0",
      ".section .tohost, \"aw\", @progbits", ".balign 8", ".globl tohost", "tohost: .dword 0"]
open(out, "w").write("\n".join(L) + "\n")
print(f"cases={case}")
