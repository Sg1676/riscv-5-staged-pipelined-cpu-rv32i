"""Hazard-focused random RV32I program generator for the 5-stage pipelined core.

usage: python3 rvgen.py <seed> <n_instr> <out.S>

The program:
  * initialises x1..x30 with random/edge values and x31 with the data-region pointer,
  * runs <n_instr> random instructions biased towards back-to-back dependencies
    (ALU->ALU, load->use, ALU->store data, LUI/AUIPC->use, ->branch, ->JALR target),
  * uses forward branches/JALs, JALR through just-computed addresses, calls/returns
    to leaf functions, and counted backward loops,
  * stores x1..x31 to a signature area and ends by storing 1 to `tohost`, then spins.
Everything is legal RV32I with aligned accesses, so the core and Sail must agree exactly.
x31 = data pointer (never overwritten), x30 = loop counter inside loops, x1 = return address in calls.
"""
import random
import sys

seed, n_instr, out = int(sys.argv[1]), int(sys.argv[2]), sys.argv[3]
rng = random.Random(seed)

EDGE = [0, 1, -1, 2, -2, 0x7FFFFFFF, -0x80000000, 0x80000000 - 2, 0x55555555, -0x55555556,
        0x0000FFFF, 0xFFFF0000 - (1 << 32), 0x7FF, 0x800, -0x800, 0xFF, 0x80, 31, 32]
IMM12_EDGE = [0, 1, -1, 2047, -2048, 0x7FF, -0x7FF, 0x400, 31, 32, 0xFF, 0x80]

R_OPS = ["add", "sub", "sll", "slt", "sltu", "xor", "srl", "sra", "or", "and"]
I_OPS = ["addi", "slti", "sltiu", "xori", "ori", "andi"]
SH_OPS = ["slli", "srli", "srai"]
BR_OPS = ["beq", "bne", "blt", "bge", "bltu", "bgeu"]
LD_OPS = {"lb": 1, "lh": 2, "lw": 4, "lbu": 1, "lhu": 2}
ST_OPS = {"sb": 1, "sh": 2, "sw": 4}

lines = []
label_no = 0
recent = []            # most recent destination registers (for dependency bias)
DATA_BYTES = 4096      # data region; x31 points at its middle, offsets -2048..2047


def new_label():
    global label_no
    label_no += 1
    return f"L{label_no}"


def emit(s):
    lines.append("    " + s)


def imm12():
    return rng.choice(IMM12_EDGE) if rng.random() < 0.3 else rng.randint(-2048, 2047)


def val32():
    v = rng.choice(EDGE) if rng.random() < 0.4 else rng.randint(-(1 << 31), (1 << 31) - 1)
    return v & 0xFFFFFFFF


class Ctx:
    def __init__(self, forbid):
        self.forbid = set(forbid)   # registers that must not be written here

    def rd(self):
        if rng.random() < 0.04:
            return 0                # writes to x0 must be discarded
        while True:
            r = rng.randint(1, 31)
            if r not in self.forbid and r != 31:
                return r

    def rs(self):
        # 70 %: a register written in the last 3 instructions (forwarding / stall paths)
        if recent and rng.random() < 0.7:
            return rng.choice(recent[-3:])
        return rng.randint(0, 31)


def wrote(r):
    if r:
        recent.append(r)
        del recent[:-6]


def rd_nz(ctx):
    while True:
        r = ctx.rd()
        if r:
            return r


def mem_op(base, off):
    """A load or store at <off>(x<base>); the address must already be valid and size-aligned."""
    if rng.random() < 0.65:
        op = rng.choice(list(LD_OPS)); d = rd_nz_cur
        emit(f"{op} x{d}, {off}(x{base})"); wrote(d)
    else:
        op = rng.choice(list(ST_OPS))
        emit(f"{op} x{rng.choice(recent[-3:]) if recent else 0}, {off}(x{base})")


def gen_addr_idiom(ctx, allow_ctrl):
    """Address-producing hazards: the base register of a load/store/JALR is written by the
    instruction(s) just before it (ALU, load, LUI, AUIPC, JAL, JALR)."""
    global rd_nz_cur
    rd_nz_cur = rd_nz(ctx)
    b = rd_nz(ctx)
    c = rd_nz(ctx)
    o = rng.randrange(-1024, 1024, 4)               # word-aligned offset inside the data region
    kind = rng.randrange(9 if allow_ctrl else 5)
    # sp(): 0-2 spacer instructions between producer and consumer -> hazard distance 1, 2 or 3.
    # Spacers never write the address register(s) being produced.
    if kind == 0:     # ALU -> address
        delta = rng.randrange(-512, 512, 4)
        emit(f"addi x{b}, x31, {delta}")
        spacers(ctx, b)
        mem_op(b, o - delta if -2048 <= o - delta < 2044 else 0)
        wrote(b)
    elif kind == 1:   # load -> address: pointer chasing (needs the load-use stall at distance 1)
        slot = rng.randrange(-2048, 2044, 4)
        emit(f"addi x{b}, x31, {o}")
        emit(f"sw x{b}, {slot}(x31)")
        emit(f"lw x{c}, {slot}(x31)")
        spacers(ctx, c)
        mem_op(c, 0)
        wrote(c)
    elif kind == 2:   # LUI -> address
        emit(f"lui x{b}, %hi(data_region+{2048 + o})")
        spacers(ctx, b)
        mem_op(b, f"%lo(data_region+{2048 + o})")
        wrote(b)
    elif kind == 3:   # AUIPC -> address
        lab = new_label()
        lines.append(f"{lab}:")
        emit(f"auipc x{b}, %pcrel_hi(data_region+{2048 + o})")
        spacers(ctx, b)
        mem_op(b, f"%pcrel_lo({lab})")
        wrote(b)
    elif kind == 4:   # load -> store address (pointer chase into a store)
        slot = rng.randrange(-2048, 2044, 4)
        emit(f"addi x{b}, x31, {o}")
        emit(f"sw x{b}, {slot}(x31)")
        emit(f"lw x{c}, {slot}(x31)")
        spacers(ctx, c)
        emit(f"sw x{rng.choice(recent[-3:]) if recent else 0}, 0(x{c})")
        wrote(c)
    elif kind == 5:   # JAL / JALR -> load address (reads code bytes: read-only, same in both memories)
        lab = new_label()
        if rng.random() < 0.5:
            emit(f"jal x{b}, {lab}")
        else:
            emit(f"la x{c}, {lab}")
            emit(f"jalr x{b}, 0(x{c})")
        lines.append(f"{lab}:")
        spacers(ctx, b)
        d = rd_nz_cur
        emit(f"lw x{d}, {rng.randrange(-16, 0, 4)}(x{b})"); wrote(d); wrote(b)
    elif kind == 6:   # load -> JALR base (return address restored from memory, then ret)
        lab = new_label(); slot = rng.randrange(-2048, 2044, 4)
        emit(f"la x{b}, {lab}")
        emit(f"sw x{b}, {slot}(x31)")
        emit(f"lw x{c}, {slot}(x31)")
        spacers(ctx, c)
        emit(f"jalr x{rd_nz_cur}, 0(x{c})")
        for _ in range(rng.randint(0, 2)):
            gen_simple(ctx)                     # skipped by the jump, never executed
        lines.append(f"{lab}:"); wrote(c); wrote(rd_nz_cur)
    elif kind == 7:   # LUI / AUIPC -> JALR base
        lab = new_label()
        if rng.random() < 0.5:
            emit(f"lui x{b}, %hi({lab})")
            spacers(ctx, b)
            emit(f"jalr x{c}, %lo({lab})(x{b})")
        else:
            l2 = new_label()
            lines.append(f"{l2}:")
            emit(f"auipc x{b}, %pcrel_hi({lab})")
            spacers(ctx, b)
            emit(f"jalr x{c}, %pcrel_lo({l2})(x{b})")
        for _ in range(rng.randint(0, 2)):
            gen_simple(ctx)                     # skipped by the jump
        lines.append(f"{lab}:"); wrote(b); wrote(c)
    else:             # ALU / JALR -> JALR base (jump to just after a jalr, then jump again)
        l1 = new_label()
        emit(f"la x{b}, {l1}")
        spacers(ctx, b)
        emit(f"jalr x{c}, 0(x{b})")          # x{c} = l1 (pc + 4 of this jalr)
        lines.append(f"{l1}:")
        n = spacers(ctx, c)
        emit(f"jalr x{rd_nz_cur}, {4 * n + 8}(x{c})")   # -> just past the nop below
        emit("nop")
        wrote(c); wrote(rd_nz_cur)


def spacers(ctx, keep):
    """Emit 0, 1 or 2 plain ALU instructions that never write <keep>; returns how many."""
    n = rng.choice([0, 0, 1, 2])
    for _ in range(n):
        gen_simple(ctx, avoid=keep)
    return n


def gen_simple(ctx, avoid=None):
    """One plain ALU instruction (used as a spacer inside idioms); never writes <avoid>."""
    d = ctx.rd()
    while d == avoid:
        d = ctx.rd()
    emit(f"{rng.choice(I_OPS)} x{d}, x{ctx.rs()}, {imm12()}"); wrote(d)


rd_nz_cur = 1


def gen_one(ctx, allow_ctrl=True):
    """Emit one 'instruction slot' (sometimes a short idiom). Returns number of slots used."""
    if rng.random() < 0.15:
        gen_addr_idiom(ctx, allow_ctrl)
        return
    k = rng.random()
    if k < 0.22:
        op = rng.choice(R_OPS); d = ctx.rd()
        emit(f"{op} x{d}, x{ctx.rs()}, x{ctx.rs()}"); wrote(d)
    elif k < 0.38:
        op = rng.choice(I_OPS); d = ctx.rd()
        emit(f"{op} x{d}, x{ctx.rs()}, {imm12()}"); wrote(d)
    elif k < 0.44:
        op = rng.choice(SH_OPS); d = ctx.rd()
        emit(f"{op} x{d}, x{ctx.rs()}, {rng.randint(0, 31)}"); wrote(d)
    elif k < 0.50:
        d = ctx.rd()
        emit(f"{rng.choice(['lui', 'auipc'])} x{d}, {rng.randint(0, 0xFFFFF)}"); wrote(d)
    elif k < 0.62:
        op = rng.choice(list(LD_OPS)); n = LD_OPS[op]; d = ctx.rd()
        off = rng.randrange(-2048, 2048 - n + 1, n)
        emit(f"{op} x{d}, {off}(x31)"); wrote(d)
        if rng.random() < 0.6:     # load-use: consume the loaded value immediately
            d2 = ctx.rd()
            emit(f"{rng.choice(R_OPS)} x{d2}, x{d}, x{ctx.rs()}"); wrote(d2)
    elif k < 0.74:
        op = rng.choice(list(ST_OPS)); n = ST_OPS[op]
        off = rng.randrange(-2048, 2048 - n + 1, n)
        emit(f"{op} x{ctx.rs()}, {off}(x31)")
        if rng.random() < 0.3:     # read back what was just stored (store->load)
            d = ctx.rd(); lop = rng.choice([o for o, s in LD_OPS.items() if s <= n])
            emit(f"{lop} x{d}, {off}(x31)"); wrote(d)
    elif k < 0.84 and allow_ctrl:
        # forward conditional branch over 0..4 random instructions
        lab = new_label()
        emit(f"{rng.choice(BR_OPS)} x{ctx.rs()}, x{ctx.rs()}, {lab}")
        for _ in range(rng.randint(0, 4)):
            gen_one(ctx, allow_ctrl=False)
        lines.append(f"{lab}:")
    elif k < 0.89 and allow_ctrl:
        # forward JAL (link register sometimes used right after)
        lab = new_label(); d = ctx.rd()
        emit(f"jal x{d}, {lab}")
        for _ in range(rng.randint(0, 3)):
            gen_one(ctx, allow_ctrl=False)
        lines.append(f"{lab}:"); wrote(d)
    elif k < 0.94 and allow_ctrl:
        # JALR through an address computed by the immediately preceding instructions
        lab = new_label(); b = ctx.rd() or 5; d = ctx.rd()
        delta = rng.choice([0, 4, 8, -4, 12])
        emit(f"la x{b}, {lab}{'-' if delta > 0 else '+'}{abs(delta)}" if delta else f"la x{b}, {lab}")
        emit(f"jalr x{d}, {delta}(x{b})")
        for _ in range(rng.randint(0, 3)):
            gen_one(ctx, allow_ctrl=False)
        lines.append(f"{lab}:"); wrote(d)
    elif k < 0.97:
        emit(rng.choice(["nop", "fence", "fence rw, rw", "addi x0, x0, 0"]))
    else:
        d = ctx.rd()
        emit(f"li x{d}, {val32()}"); wrote(d)


main = Ctx(forbid=[])
lines += [".section .text.init", ".globl _start", "_start:"]
for r in range(1, 31):
    emit(f"li x{r}, {val32()}")
emit("la x31, data_region + 2048")

n_funcs = 3
done = 0
while done < n_instr:
    k = rng.random()
    if k < 0.04:
        # counted loop (x30 is the counter; body must not touch x30/x31)
        lab = new_label(); body = rng.randint(3, 10); iters = rng.randint(1, 5)
        emit(f"li x30, {iters}")
        lines.append(f"{lab}:")
        loop = Ctx(forbid=[30])
        for _ in range(body):
            gen_one(loop, allow_ctrl=rng.random() < 0.5)
        emit("addi x30, x30, -1")
        emit(f"bnez x30, {lab}")
        done += body + 3
    elif k < 0.07:
        emit(f"jal x1, func{rng.randrange(n_funcs)}")   # call; function returns via x1
        wrote(1); done += 1
    else:
        gen_one(main); done += 1

# signature: all registers to memory, then pass to tohost
emit("la x30, signature")
for r in range(1, 32):
    if r != 30:
        emit(f"sw x{r}, {4 * r}(x30)")
emit("li x1, 1")
emit("la x30, tohost")
emit("sw x1, 0(x30)")
emit("sw x0, 4(x30)")      # RV32 HTIF: Sail acts on the upper-word write
lines.append("end_loop:")
emit("j end_loop")

# leaf functions: must not write x1 (return address), x31; return with jalr x0, 0(x1)
for f in range(n_funcs):
    lines.append(f"func{f}:")
    fctx = Ctx(forbid=[1])
    for _ in range(rng.randint(0, 6)):
        gen_one(fctx, allow_ctrl=False)
    emit("jalr x0, 0(x1)")

lines += [".section .data", ".balign 16", "data_region:"]
for _ in range(DATA_BYTES // 4):
    lines.append(f"    .word 0x{val32():08x}")
lines += [".balign 16", "signature:", "    .space 128",
          ".section .tohost, \"aw\", @progbits", ".balign 8", ".globl tohost", "tohost: .dword 0",
          ".globl fromhost", "fromhost: .dword 0"]

open(out, "w").write("\n".join(lines) + "\n")
