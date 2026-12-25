#!/bin/bash
# Random lock-step regression against the Sail reference model.
# For each seed: generate a random RV32I program (rvgen.py), run it on Sail (instruction trace)
# and on the core (tb_trace.sv: every register write and store, with its PC), then compare the
# two traces entry by entry (compare.py). The first difference is reported with its PC.
#
# usage: run_random.sh <first_seed> <count> <n_instr> [rtl_dir] [mem_dir] [out_dir]
#   rtl_dir / mem_dir let mutants.sh run modified copies of the design.
set -u
HERE=$(cd "$(dirname "$0")" && pwd)
source "$HERE/../env.sh"
FIRST=$1; COUNT=$2; N=$3
SRC_DIR=${4:-$RTL}; MEM=${5:-$HARNESS/mem}; OUT=${6:-$BUILD/random}
mkdir -p "$OUT"
SRCS=$(ls "$SRC_DIR"/*.sv | grep -v -E '/(im|dm)\.sv$' | tr '\n' ' ')

# build the trace simulator once (with Verilator line coverage)
verilator --cc --exe --build --timing -j 4 --coverage-line "$HERE/sim_main_cov.cpp" $VFLAGS \
  --top-module tb_trace -Mdir "$OUT/obj" "$HERE/tb_trace.sv" "$HARNESS/mem/im.sv" "$MEM/dm.sv" $SRCS \
  > "$OUT/verilator_build.log" 2>&1 || { echo "VERILATOR BUILD FAILED"; tail -20 "$OUT/verilator_build.log"; exit 1; }

pass=0; fail=0; gen=0; : > "$OUT/summary.txt"
for s in $(seq "$FIRST" $((FIRST + COUNT - 1))); do
  d=$OUT/seed_$s; rm -rf "$d"; mkdir -p "$d"
  python3 -I "$HERE/rvgen.py" "$s" "$N" "$d/t.S"
  if ! "${RISCV_PREFIX}gcc" -march=rv32i -mabi=ilp32 -nostdlib -nostartfiles -static -T "$HERE/link.ld" \
       "$d/t.S" -o "$d/t.elf" 2> "$d/build.log"; then
    echo "seed $s BUILD_ERROR" | tee -a "$OUT/summary.txt"; fail=$((fail+1)); continue
  fi
  "${RISCV_PREFIX}objdump" -d "$d/t.elf" > "$d/t.dis"
  elf2hex "$d/t.elf" "$d/t.hex"
  th=$(sym "$d/t.elf" tohost)
  # reference run (loops can repeat code, so allow 20x the static length)
  timeout 120 "$SAIL" --config "$SAIL_CFG" --trace-instr --trace-gpr --trace-mem --trace-output "$d/sail.trace" \
       --inst-limit $((20 * N + 20000)) "$d/t.elf" > "$d/sail.log" 2>&1
  if ! grep -q SUCCESS "$d/sail.log"; then
    # Sail itself did not finish: the generated program is invalid -> generator problem, not a CPU result
    gen=$((gen+1)); echo "seed $s GEN_ERROR (Sail did not finish)" | tee -a "$OUT/summary.txt"
    rm -f "$d/sail.trace"; continue
  fi
  ( cd "$d" && "$OUT/obj/Vtb_trace" +hex=t.hex +tohost=$th +trace=core.trace +maxcycles=$((40 * N + 50000)) > sim.log 2>&1 )
  res=$(grep -o 'RESULT [A-Z]*' "$d/sim.log" | awk '{print $2}')
  cmp=$(python3 -I "$HERE/compare.py" "$d/sail.trace" "$d/core.trace" "$d/cov.json" "$th"); rc=$?
  if [ $rc -eq 0 ] && [ "$res" = PASS ]; then
    pass=$((pass+1)); echo "seed $s PASS  $cmp" >> "$OUT/summary.txt"
    rm -f "$d/sail.trace" "$d/core.trace"          # keep disk use small; cov.json/coverage.dat stay
  else
    fail=$((fail+1)); echo "seed $s FAIL  core=$res  $(echo "$cmp" | head -1)" | tee -a "$OUT/summary.txt"
    echo "$cmp" > "$d/mismatch.txt"
  fi
done
echo "TOTAL pass=$pass fail=$fail gen_error=$gen"
