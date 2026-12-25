#!/bin/bash
# Dhrystone 2.1 (1000 runs) on the core in Verilator, at -O2 and -O3, for each available compiler.
# The core has no cycle counter: setStats() stores 1 / 2 to 0x001FFF00 and the testbench counts the
# cycles between the two stores. Final values are checked against Dhrystone's expected values from
# a memory dump (printf is a no-op on this bare-metal core).   DMIPS/MHz = 1e6 / (cycles_per_run * 1757)
# usage: run_dhrystone.sh            (compilers: $DHRY_COMPILERS, default "riscv64-unknown-elf- $RISCV_PREFIX")
set -u
HERE=$(cd "$(dirname "$0")" && pwd)
source "$HERE/../../verification/env.sh"
W=$BUILD/dhrystone; rm -rf "$W"; mkdir -p "$W"
verilator --binary $VFLAGS --top-module tb_dhry -Mdir "$W/obj" \
  "$HERE/tb_dhry.sv" "$HARNESS/mem/im.sv" "$HARNESS/mem/dm.sv" $RTL_SRCS > "$W/build.log" 2>&1 \
  || { echo "VERILATOR BUILD FAILED"; tail -20 "$W/build.log"; exit 1; }
printf "%-28s %-4s %12s %12s %10s %s\n" COMPILER OPT CYC_MEASURED CYC_PER_RUN DMIPS/MHz RESULTS > "$W/summary.txt"
cd "$HERE"
for P in ${DHRY_COMPILERS:-riscv64-unknown-elf- $RISCV_PREFIX}; do
  command -v "${P}gcc" > /dev/null || { echo "skipping ${P}gcc (not found)"; continue; }
  ver=$("${P}gcc" -dumpversion); major=${ver%%.*}
  STD=""; [ "$major" -ge 14 ] && STD="-std=gnu89"   # GCC >= 14 rejects Dhrystone's K&R C by default
  for O in O2 O3; do
    d=$W/gcc$ver-$O; mkdir -p "$d"
    "${P}gcc" $STD -march=rv32i -mabi=ilp32 -$O -fno-builtin -nostdlib -nostartfiles -static -T link.ld \
      -I. -Iinc crt0.S dhrystone.c dhrystone_main.c support.c -lgcc -o "$d/dhry.elf" 2> "$d/build.log" \
      || { echo "build failed: ${P}gcc -$O"; continue; }
    "${P}nm" "$d/dhry.elf" > "$d/nm.txt"
    elf2hex "$d/dhry.elf" "$d/dhry.hex"
    halt=$(awk '$3=="rvmodel_halt_loop"{print $1}' "$d/nm.txt")
    db=$("${P}objdump" -h "$d/dhry.elf" | awk '$2==".data"{print $4}'); [ -z "$db" ] && db=$(awk '$3=="__bss_start"{print $1}' "$d/nm.txt")
    # dump from .data up to the stack top (0x1FF000): globals and the alloca'd records
    ( cd "$d" && "$W/obj/Vtb_dhry" +hex=dhry.hex +halt=$halt +db=$db +de=001FF000 > sim.log 2>&1 )
    m=$(awk '/CYCLES_MEASURED/{print $2}' "$d/sim.log")
    python3 -I "$HERE/dhry_check.py" "$d/nm.txt" "$d/data_dump.txt" 1000 > "$d/check.txt"
    r=$(awk '/DHRYSTONE_RESULTS/{print $2}' "$d/check.txt")
    python3 -I -c "m=$m; c=m/1000; print('%-28s %-4s %12d %12.1f %10.3f %s' % ('${P}gcc $ver', '$O', m, c, 1e6/(c*1757), '$r'))" >> "$W/summary.txt"
  done
done
cat "$W/summary.txt"
