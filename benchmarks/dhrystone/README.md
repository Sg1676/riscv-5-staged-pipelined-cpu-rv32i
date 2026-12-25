# Dhrystone 2.1

Bare-metal Dhrystone 2.1 (source from riscv-tests `benchmarks/dhrystone`, `no-inline` pragma kept),
1,000 runs, compiled with `-march=rv32i -mabi=ilp32` (no M extension: multiply/divide via libgcc).

* `crt0.S` sets the stack below the timing marker, clears `.bss`, calls `main` and stops in a
  self-loop at `rvmodel_halt_loop`.
* The core has no cycle counter. `setStats()` (`support.c`) stores 1 and then 2 to address
  `0x001FFF00`, and `tb_dhry.sv` counts the cycles between the two stores.
* `printf` is a no-op. `dhry_check.py` checks Dhrystone's expected final values (globals and both
  records) from a memory dump taken by the testbench.

```bash
bash benchmarks/dhrystone/run_dhrystone.sh     # -O2 and -O3 for each available compiler
```

| Compiler | Flags | Cycles / run | DMIPS/MHz | Final values |
|---|---|---:|---:|---|
| riscv64-unknown-elf-gcc 13.2 | -O2 | 801.0 | 0.711 | all correct |
| riscv64-unknown-elf-gcc 13.2 | -O3 | 792.0 | 0.719 | all correct |
| riscv-none-elf-gcc 15.2 | -O2 | 779.0 | 0.731 | all correct |
| riscv-none-elf-gcc 15.2 | -O3 | 770.0 | 0.739 | all correct |

DMIPS/MHz = 1,000,000 / (cycles per run x 1757). GCC 14 and later need `-std=gnu89`, because
Dhrystone is written in K&R C. The memories are single-cycle, as in the RTL.
