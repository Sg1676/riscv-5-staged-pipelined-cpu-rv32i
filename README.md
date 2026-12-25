# RISC-V 5-Stage Pipelined CPU (RV32I)

A 32-bit RISC-V processor written in SystemVerilog: a classic in-order **5-stage pipeline**
(IF, ID, EX, MEM, WB) implementing the **RV32I** base integer ISA, plus a custom **DOTPROD**
instruction (4-lane signed 8-bit dot product). The design is verified against the official RISC-V
architectural tests and the Sail reference model, by random instruction-level lock-step simulation,
and with formal bounded proofs (riscv-formal). It is benchmarked with Dhrystone and implemented on
Xilinx 7-series FPGAs.

| | |
|---|---|
| ISA | RV32I (all 37 computational / control / load-store instructions, FENCE as no-op) + custom-0 DOTPROD |
| Pipeline | 5 stages, full forwarding, 1-cycle load-use stall, branches/jumps resolved in EX |
| Compliance | **39 / 39** RISC-V Architectural Certification Tests (ACT4, Sail 0.16 reference) |
| Random lock-step | **1,000 / 1,000** random programs, **7.68 M instructions**, 0 mismatches vs Sail |
| Formal | **44 / 44** riscv-formal checks (all 37 RV32I instruction checks + register, PC, uniqueness, causality, liveness) |
| Coverage | 38/38 instructions, 138/138 pipeline-hazard combinations, 100 % of reachable RTL lines |
| Performance | **0.71 DMIPS/MHz** (Dhrystone 2.1, GCC 13.2 -O2) |
| FPGA | **69 MHz** (timing met) on xc7z020 (PYNQ-Z2): 1,552 LUTs, 564 FFs, 0 DSP |

---

## Microarchitecture

```
        IF                ID                      EX                        MEM              WB
  +-----------+    +---------------+    +-----------------------+    +--------------+   +-----------+
  | PC        |    | decode (cd)   |    | operand forwarding    |    | data memory  |   | write-back|
  | instr mem |--->| immgen        |--->| exu: adder / logic /  |--->| byte/half/   |-->| mux       |
  |           |    | register file |    |   shift / compare /   |    | word + sign/ |   | (ALU/load/|
  |           |    | (WB bypass)   |    |   DOTPROD             |    | zero extend  |   |  PC+4/LUI)|
  +-----------+    +---------------+    | branch unit, targets  |    +--------------+   +-----------+
        ^      IF/ID      |       ID/EX +-----------+-----------+  EX/MEM          MEM/WB    |
        |                 |                         |                                        |
        +--- next PC: PC+4 / branch / JAL / JALR ---+     forwarding: EX/MEM -> EX, MEM/WB -> EX,
             (stall: hold PC and IF/ID)                               WB -> ID (register-file bypass)
```

* **Hazards.** Data hazards are resolved by forwarding from EX/MEM and MEM/WB into EX, plus a
  write-back bypass in ID, so back-to-back dependent instructions run without stalls. A load
  followed by a dependent instruction stalls one cycle. Branches and jumps resolve in EX
  (static not-taken); a taken branch or jump flushes the two younger instructions.
* **Execution unit** (`exu`): all functional units evaluate in parallel and one result is selected.
  A 32-bit **Kogge-Stone** parallel-prefix adder produces the N/Z/C/V flags used by the branch
  unit; a barrel shifter, a comparator, a logic unit and the DOTPROD unit complete it.
* **DOTPROD** (custom-0, opcode `0001011`, R-type):
  `rd = sum over k=0..3 of signed(rs1[8k+7:8k]) * signed(rs2[8k+7:8k])`, built from four
  **radix-4 Booth** 8x8 signed multipliers. Assembler: `.insn r 0x0B, 0, 0, rd, rs1, rs2`.
* **Memories**: separate instruction and data memories (128 x 32-bit each, single-cycle read).
  The data memory implements SB/SH/SW byte lanes and LB/LH/LBU/LHU sign/zero extension.

More detail: [docs/architecture.md](docs/architecture.md).

## Verification

| Method | What it shows | Result |
|---|---|---|
| [ACT4](https://github.com/riscv-non-isa/riscv-arch-test) architectural tests | every RV32I instruction matches the specification (expected values from the Sail model) | 39 / 39 PASS |
| Vivado xsim cross-check | a second simulator gives identical results and cycle counts | identical |
| Random lock-step vs Sail | random programs biased towards pipeline hazards produce exactly Sail's register writes and stores, compared instruction by instruction | 1,000 / 1,000 programs, 7,679,167 instructions, 0 mismatches |
| Bug re-injection | the lock-step checker detects real bugs (four historical bugs put back one at a time) | 4 / 4 caught |
| Functional coverage | instructions and producer->consumer hazards at distance 1-3 | 38/38, 138/138 |
| RTL line coverage (Verilator) | no part of the design is left unexercised | 100 % of reachable lines |
| DOTPROD | exhaustive 8x8 multiplier check + random dot products (xsim); self-checking programs on the core | 265,536 + 3,472 checks, 0 errors |
| [riscv-formal](https://github.com/YosysHQ/riscv-formal) | bounded proofs over **all** instruction sequences: each instruction's semantics, register consistency (forwarding), PC continuity, uniqueness, causality, liveness | 44 / 44 PASS |

Methods, depths, assumptions and the bugs found during verification:
[docs/verification.md](docs/verification.md).

## Performance

| Compiler | Flags | Cycles / run | DMIPS/MHz |
|---|---|---:|---:|
| GCC 13.2 | -O2 | 801 | 0.711 |
| GCC 13.2 | -O3 | 792 | 0.719 |
| GCC 15.2 | -O2 | 779 | 0.731 |
| GCC 15.2 | -O3 | 770 | 0.739 |

Dhrystone 2.1, 1,000 runs, `-march=rv32i` (multiply/divide in software), all final values checked.
FPGA (Vivado 2025.1, out-of-context, xc7z020clg400-1): timing met at 14.5 ns with +0.515 ns slack,
critical path 13.985 ns, i.e. about **49 DMIPS** at 69 MHz. The critical path is the EX stage:
forwarding mux -> Kogge-Stone adder -> EX/MEM register.

## Repository layout

```
rtl/                    the CPU (top: datapath_top)
tb/                     unit testbenches (adder, Kogge-Stone, shifter, exu) and the top-level testbench
sw/program.hex          sample program loaded by the instruction memory
verification/
  act4/                 ACT4 configuration (UDB, Sail, linker script, halt macros) + testbench
  random/               random program generator, trace testbench, Sail comparison, coverage, mutants
  dotprod/              DOTPROD unit and in-core tests
  formal/               riscv-formal wrapper, configuration and RVFI verification copy of the core
  xsim/                 Vivado xsim cross-check
benchmarks/dhrystone/   bare-metal Dhrystone 2.1 + testbench and result checker
fpga/                   Vivado project script, Fmax flow, timing / utilisation reports
docs/                   architecture and verification write-ups
results/                summaries of the runs reported above
```

## Running it

Prerequisites (versions used for the results above):
Verilator 5.020, xPack `riscv-none-elf-gcc` 15.2 (on `PATH`), Sail RISC-V 0.16 (`sail_riscv_sim`),
Python 3.10+, a [riscv-arch-test](https://github.com/riscv-non-isa/riscv-arch-test) checkout set up
as its README describes (for ACT4), OSS CAD Suite with yosys-slang and a riscv-formal checkout
(for formal), Vivado 2025.1 (xsim, FPGA). The bash flows run on Linux or WSL2; generated files go to
`build/` (override with `BUILD=...`). On WSL2, keep the clone (or `BUILD`) in the Linux filesystem:
running from `/mnt/c` is far slower.

```bash
# RISC-V architectural tests (ACT4)
ACT4_DIR=~/riscv-arch-test bash verification/act4/build_elfs.sh
ACT4_DIR=~/riscv-arch-test bash verification/act4/run_act4.sh

# random lock-step against Sail: 1000 programs x 3000 instructions, then coverage
bash verification/random/run_random.sh 1 1000 3000
python3 verification/random/coverage_report.py build/random build/random/coverage_report.txt
bash verification/random/mutants.sh          # re-inject historical bugs: all must be caught
bash verification/dotprod/run_dotprod.sh
bash verification/random/line_coverage.sh

# formal (riscv-formal)
RISCV_FORMAL=~/riscv-formal bash verification/formal/run_formal.sh

# Dhrystone
bash benchmarks/dhrystone/run_dhrystone.sh
```

```powershell
# Vivado (Windows): xsim cross-check, DOTPROD unit test, project and Fmax
.\verification\xsim\run_xsim.ps1
.\verification\dotprod\run_dotprod_unit_xsim.ps1
vivado -mode batch -source fpga/create_project.tcl
vivado -mode batch -source fpga/fmax/fmax.tcl -tclargs 14.5
```

## Limitations

* No trap support: ECALL and EBREAK execute as no-ops, misaligned loads/stores access the aligned
  word, and unknown opcodes are ignored. The RISC-V specification requires traps in these cases,
  so the core is verified for programs that do not rely on them (ACT4 configuration without
  privileged tests; formal checks assume aligned accesses and jump targets).
* No CSRs (no Zicsr), interrupts or privilege modes.
* The 128-word memories model single-cycle FPGA distributed RAM; Dhrystone runs in simulation with
  larger harness memories of the same timing.
* The results are self-run; this is not an official RISC-V International certification.

## License

[MIT](LICENSE). The Dhrystone sources in `benchmarks/dhrystone` come from
[riscv-tests](https://github.com/riscv-software-src/riscv-tests) and keep their original terms.
