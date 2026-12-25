# Verification

The design was verified in four independent ways, from the official specification tests to formal
proofs. All results below come from the scripts in `verification/` and can be reproduced.

| Tool | Version |
|---|---|
| riscv-arch-test (ACT4) | commit `2e98000625044721ad1b0a586b64d92cdf88f0ee` |
| Sail RISC-V model | 0.16 |
| GCC | xPack riscv-none-elf-gcc 15.2.0 (binutils 2.45); GCC 13.2 for Dhrystone comparison |
| Verilator | 5.020 |
| Vivado / xsim | 2025.1 |
| riscv-formal | commit `c992aa6`, OSS CAD Suite 2026-12-20 (Yosys 0.72 + slang, SymbiYosys, boolector, yices) |

## 1. RISC-V Architectural Certification Tests (ACT4)

ACT4 selects the tests that apply to a configuration, runs each on the Sail reference model to
obtain the expected results, and compiles them into **self-checking** ELFs.

Configuration (`verification/act4/config`):
* UDB: `I` only, plus the `Sm` parameter block UDB requires, with every CSR described as absent.
  `include_priv_tests: False` (the core has no CSRs or traps).
* `rvmodel_macros.h`: pass = store 1 to `tohost`, fail = store 3, then a self-loop (no
  ebreak/semihosting). No console.
* Memory map: one 2 MiB RAM at 0x0 (the reset PC), in both `link.ld` and `sail.json`.

Testbench (`harness/tb_act4.sv`): the test ends at the core's first store to `tohost`; value 1 =
PASS, anything else = FAIL, no store within 2,000,000 cycles = TIMEOUT.

**Result: 39 / 39 PASS** (add ... xori, all loads/stores, branches, jal/jalr, lui/auipc, fence, nop).
Every ELF was also run on Sail by itself (39/39). Negative controls confirm the testbench: the
original (unfixed) design fails all 39 tests, and a deliberately broken LBU gives exactly one FAIL
(I-lbu-00, `tohost = 3`).

The same tests and Dhrystone were re-run in **Vivado xsim** (`verification/xsim`): identical
results, identical cycle counts and identical Dhrystone memory dumps.

## 2. Random instruction-level lock-step against Sail

ACT4 checks each instruction in isolation; pipeline bugs appear when instructions interact. The
random flow (`verification/random`) targets exactly that.

* `rvgen.py` generates random RV32I programs. 70 % of source operands come from the last three
  results. The mix includes load-use pairs, store-after-compute, store-then-load, LUI/AUIPC, forward
  branches, JAL/JALR, calls/returns, counted loops and edge values (0, -1, 0x80000000,
  0x7FFFFFFF, ...). It also produces **address hazards**: pointer chasing, a return address
  reloaded then used by JALR, LUI/AUIPC-built addresses and JALR chains, each with 0-2 spacer
  instructions, so the producer->consumer distance is 1, 2 or 3 (EX/MEM forward, MEM/WB forward,
  register-file bypass).
* `tb_trace.sv` logs every register write (WB) and every store (MEM) with its PC. It only observes
  existing pipeline registers.
* `compare.py` compares that log with Sail's instruction trace of the same program, entry by entry,
  and reports the first mismatch (PC, register or address, expected and actual value).

**Result: 1,000 / 1,000 programs (3,000 instructions each) matched; 7,679,167 instructions executed,
0 mismatches.**

**Does it catch bugs?** `mutants.sh` re-injects each of the four functional bugs listed in section 5,
one at a time. Every one is caught in every seed, with the exact failing instruction, e.g.
`pc=0x2c x7 expected 0xd1431193, core 0x1e878fc8` for the LUI forwarding bug.

**Coverage** (`coverage_report.py`):
* 38 / 38 RV32I instructions executed.
* 138 / 138 hazard bins: producer {ALU, load, LUI, AUIPC, JAL, JALR} -> consumer {ALU rs1, ALU rs2,
  load address, store address, store data, branch rs1, branch rs2, JALR base} at distance 1, 2 and
  3. JAL/JALR -> store address is not applicable: it would be self-modifying code, which a core with
  separate instruction and data memories does not support.

**RTL line coverage** (Verilator, `line_coverage.sh`, random programs + DOTPROD programs): 277 of
289 coverage points are hit. Of the 12 that are not, 5 are in the testbench and harness memories.
The other 7 are RTL lines that cannot be reached: five `default:` arms of fully decoded `case`
statements, and the ROR/ROL cases of `shifter_unit`, which `alu_control` never selects (RV32I has
no rotates). **Every reachable RTL line is executed**
([results/rtl_line_coverage.txt](../results/rtl_line_coverage.txt)).

## 3. DOTPROD

Sail does not model custom instructions, so DOTPROD has its own tests:
* `tb_dotprod_unit.sv` (Vivado xsim): `mult8x8` for all **65,536** signed 8x8 pairs, then
  **200,000** random DOTPRODs through the real `exu`. **265,536 checks, 0 errors.**
* `dotprod_gen.py` / `run_dotprod.sh`: self-checking programs on the full core covering edge bytes,
  operands from `li` and from loads (load-use), chained DOTPRODs, result stored and reloaded,
  `rd == rs1 == rs2`, and x0. **20 / 20 programs, 3,472 results correct.**

## 4. Formal verification (riscv-formal)

[riscv-formal](https://github.com/YosysHQ/riscv-formal) proves properties with SMT solvers for
**every** possible instruction sequence and memory content within a bounded number of cycles. The
core reports each retiring instruction on an RVFI (RISC-V Formal Interface) port.

* `formal/rtl/datapath_top_rvfi.sv` is a verification copy of `rtl/datapath_top.sv` with the RVFI
  port. The instruction memory and the data memory's storage array become ports, so the solver
  chooses the instructions and the memory contents freely. RVFI fields travel down the pipeline
  with each instruction and are reported in WB. `formal/diff_vs_original.sh` shows that the
  pipeline logic is identical to `rtl/`.
* Assumptions (`formal/riscv-formal/wrapper.sv`). The core has no traps, so it is checked for
  programs that do not need them: branch/JAL/JALR targets are 4-byte aligned, and loads/stores are
  naturally aligned. These are stated on architectural values (instruction bits and source
  register value), so a core that computed a wrong address could not hide behind them.

| Check | Proves (for every instruction sequence within the depth) | Depth | Result |
|---|---|---:|---|
| `insn_*` x 37 | each RV32I instruction's result, next PC and memory access match the ISA specification, whatever precedes it | 20 | 37 / 37 PASS |
| `reg` | every register read returns the last value written to it (forwarding, stall, bypass) | 15 | PASS |
| `pc_fwd`, `pc_bwd` | consecutive instructions' PCs chain correctly (no lost or duplicated control flow) | 25 | PASS |
| `unique` | no instruction retires twice | 25 | PASS |
| `causal` | no instruction uses a value produced by a younger instruction | 25 | PASS |
| `liveness` | instructions keep retiring (no deadlock) | 30 | PASS |
| `cover` | the checks are not vacuous: >= 10 retirements, a JALR and an SB are reachable | 20 | PASS |

`reg` was also attempted at depth 25. After 100 minutes the solver had not finished; it found no
counterexample. Depth 15 covers about ten retired instructions before the checked one, well beyond
the three-instruction forwarding window.

## 5. Bugs found and fixed

The first compliance runs of the original design found five bugs, all in `datapath_top.sv` and
`dm.sv`. The verification above found no further bugs.

| # | Bug | Symptom | Fix |
|---|---|---|---|
| 1 | Store data taken from the un-forwarded register value | a store right after the instruction computing its data stored the old value | `rs2_data_mem <= forward_b_val` |
| 2 | LUI's ALU result was `rs1 + imm`, but LUI has no rs1 (those bits are immediate) | the value forwarded to the next instruction was wrong (`lui` + `addi`, i.e. every `li`) | ALU operand A = 0 for LUI |
| 3 | JALR target from the un-forwarded rs1 | JALR jumped to a wrong address when rs1 was written by one of the two previous instructions (`auipc` + `jalr`, returns) | `jalr_target = (forward_a_val + imm) & ~1` |
| 4 | Memory supported only whole words | SB/SH overwrote the full word; LB/LH/LBU/LHU returned the full word without extension | funct3 carried to MEM; byte-lane stores and sign/zero-extending loads in `dm.sv` |
| 5 | Six signals used before their declaration | illegal in SystemVerilog: Vivado xsim refused to compile the design | declarations moved before first use (no logic change) |

With the original design, 1 of the 38 tests of the earlier riscv-arch-test 2.7.4 suite passed. The
count rose to 3, 30, 32 and finally 38 as fixes 1 to 4 were applied. Fix 2 alone fixed 27 tests,
because every `li` of a large constant expands to `lui` + `addi`.

## 6. Known behaviour outside the verified scope

* ECALL / EBREAK execute as no-ops; misaligned loads/stores access the aligned word; unknown opcodes
  are ignored (no traps).
* `shifter_unit` contains rotate logic that RV32I never selects (removed by synthesis).
* Forwarding from EX/MEM always forwards the ALU result; for JAL/JALR the link value is PC+4. This is
  safe because a taken jump flushes the next two instructions, which is confirmed by the random
  tests at distance 1 and by the formal `reg` check. It would need revisiting if branch prediction
  were added.
