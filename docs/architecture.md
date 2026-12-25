# Microarchitecture

Top module: `rtl/datapath_top.sv` (`clk`, synchronous active-high `rst`). Reset PC = 0x0.

## Pipeline

| Stage | Work | Main modules |
|---|---|---|
| IF | PC register, instruction fetch (single-cycle read), PC + 4 | `pc`, `im` |
| ID | decode, immediate generation, register read with write-back bypass, load-use hazard detection | `cd`, `immgen`, `reg_file` |
| EX | operand forwarding, execution, branch condition, branch/jump target, next-PC selection | `forwarding_unit`, `exu`, `branch_unit` |
| MEM | data memory access with byte lanes and load extension | `dm` |
| WB | result select: ALU / load data / PC + 4 (JAL, JALR) / immediate (LUI); register write | write-back mux in `datapath_top` |

Pipeline registers: IF/ID (`instruction_id`, `pc_id`), ID/EX (`*_ex`), EX/MEM (`*_mem`),
MEM/WB (`*_wb`).

## Hazard handling

**Forwarding (EX).** `forwarding_unit` compares the EX-stage source registers with the destination
registers in MEM and WB. MEM has priority (it holds the youngest result), and x0 is never forwarded:

```
forwardA = (regwrite_mem && rd_mem != 0 && rd_mem == rs1_ex) ? EX/MEM ALU result
         : (regwrite_wb  && rd_wb  != 0 && rd_wb  == rs1_ex) ? WB write data
         :                                                     ID/EX register value
```

The forwarded values feed the ALU operands, the **store data** (EX/MEM) and the **JALR target**.

**Write-back bypass (ID).** A register written in WB in the same cycle as it is read in ID is taken
from the write-back data instead of the register file.

**Load-use stall.** When the instruction in EX is a load whose destination matches a source of the
instruction in ID, the PC and IF/ID are held and a bubble enters EX (one cycle). The loaded value
then reaches EX through the MEM/WB forwarding path.

**Control hazards.** Branches and jumps resolve in EX (static predict-not-taken). The branch unit
evaluates BEQ/BNE/BLT/BGE/BLTU/BGEU from the adder's N/Z/C/V flags of `rs1 - rs2`. A taken
branch, JAL or JALR redirects the PC and flushes IF/ID and ID/EX, a 2-cycle penalty.

| Event | Penalty |
|---|---|
| dependent ALU instruction (distance 1-3) | 0 cycles (forwarding / bypass) |
| load followed by a dependent instruction | 1 cycle |
| taken branch, JAL, JALR | 2 cycles |

## Execution unit (`exu`)

All units compute in parallel; `alu_control` selects one result.

* **Adder** (`adder_unit`): 32-bit **Kogge-Stone** parallel-prefix adder (`kogge_stone_32`,
  `gp_cell`, `combine_cell`) used for add/sub, address generation and branch comparison; produces
  N, Z, C, V.
* **Shifter** (`shifter_unit`, `barrel_shifter`, `right_shifter`): SLL / SRL / SRA.
* **Comparator** (`compare_unit`): SLT / SLTU.
* **Logic unit** (`logic_unit`): AND / OR / XOR.
* **DOTPROD** (`dotprod`): four **radix-4 Booth** 8x8 signed multipliers (`mult8x8`, `pp_array`,
  `ppg` booth encoder, `pp_gen`, `wallace_red`) and a 4-input adder.

## DOTPROD custom instruction

| Field | Value |
|---|---|
| Opcode | `0001011` (custom-0), R-type; funct3 / funct7 ignored |
| Operation | `rd = s8(rs1[7:0])*s8(rs2[7:0]) + s8(rs1[15:8])*s8(rs2[15:8]) + s8(rs1[23:16])*s8(rs2[23:16]) + s8(rs1[31:24])*s8(rs2[31:24])` |
| Latency | single cycle in EX, fully forwarded like any ALU result |
| Assembly | `.insn r 0x0B, 0, 0, rd, rs1, rs2` |

## Memories

Separate instruction and data memories (Harvard), 128 x 32-bit each, with single-cycle
(combinational) read and synchronous write. They map to FPGA distributed RAM. The data memory
(`dm`) receives funct3 in the MEM stage:
* SB / SH write only their byte lanes, SW the full word;
* LB / LH sign-extend, LBU / LHU zero-extend, LW returns the word.

The instruction memory loads `program.hex` (`$readmemh`, one 32-bit word per line) through the
`INIT_FILE` parameter.

## FPGA implementation

Vivado 2025.1, out-of-context, xc7z020clg400-1 (`fpga/fmax/fmax.tcl`):

| Metric | Value |
|---|---|
| Timing | met at 14.5 ns, WNS +0.515 ns |
| Critical path | 13.985 ns: MEM/WB rd -> forwarding compare/mux -> Kogge-Stone adder -> EX/MEM (18 logic levels, ~70 % routing) |
| Fmax | **69 MHz** (timing met; 71.5 MHz from slack is an estimate) |
| Resources | 1,552 LUTs (108 as distributed RAM), 564 flip-flops, 38 F7 muxes, 0 DSP |

Since `datapath_top` has no outputs, the Fmax flow uses `fpga/fmax/datapath_top_fmax.sv`. That copy
exposes the write-back data and gives the instruction memory a write port, so synthesis cannot
remove the core or constant-fold a fixed program. Its pipeline logic is unchanged.
