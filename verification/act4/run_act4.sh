#!/bin/bash
# Run every ACT4 ELF on the core (Verilator) and report PASS/FAIL per test.
# The test ends at the core's first store to `tohost`: 1 = PASS, anything else = FAIL,
# no store within 2,000,000 cycles = TIMEOUT (counts as FAIL).
# usage: run_act4.sh [elf_dir]   (default: $ACT4_DIR/work/rv32i-5stage/elfs)
set -u
source "$(dirname "$0")/../env.sh"
ELFS=${1:-${ACT4_DIR:?set ACT4_DIR or pass the ELF directory}/work/rv32i-5stage/elfs}
OUT=$BUILD/act4; rm -rf "$OUT"; mkdir -p "$OUT"
verilator --binary $VFLAGS --top-module tb_act4 -Mdir "$OUT/obj" \
  "$HARNESS/tb_act4.sv" "$HARNESS/mem/im.sv" "$HARNESS/mem/dm.sv" $RTL_SRCS > "$OUT/build.log" 2>&1 \
  || { echo "VERILATOR BUILD FAILED"; tail -30 "$OUT/build.log"; exit 1; }
printf "%-16s %-8s %10s\n" TEST RESULT CYCLES > "$OUT/summary.txt"
: > "$OUT/tohost.txt"
for e in $(find "$ELFS" -name '*.elf' | sort); do
  t=$(basename "$e" .elf); d=$OUT/$t; mkdir -p "$d"
  elf2hex "$e" "$d/$t.hex"
  "${RISCV_PREFIX}objdump" -d "$e" > "$d/$t.dis"
  th=$(sym "$e" tohost); echo "$t $th" >> "$OUT/tohost.txt"
  ( cd "$d" && "$OUT/obj/Vtb_act4" +hex=$t.hex +tohost=$th > sim.log 2>&1 )
  r=$(grep -o -E 'RESULT (PASS|FAIL|TIMEOUT)' "$d/sim.log" | awk '{print $2}'); [ -z "$r" ] && r=SIMERR
  c=$(grep -o -E 'cycles=[0-9]+' "$d/sim.log" | cut -d= -f2)
  printf "%-16s %-8s %10s\n" "$t" "$r" "${c:--}" >> "$OUT/summary.txt"
done
cat "$OUT/summary.txt"
echo "PASS: $(grep -c ' PASS ' "$OUT/summary.txt") / $(($(wc -l < "$OUT/summary.txt") - 1))"
