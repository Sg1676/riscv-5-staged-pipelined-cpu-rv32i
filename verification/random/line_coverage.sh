#!/bin/bash
# RTL line coverage: merge Verilator coverage from all random seeds, plus the DOTPROD programs
# (run here on the same coverage-instrumented simulator, since Sail cannot run custom
# instructions), and list every RTL line that was never executed.
# Run after run_random.sh (and verification/dotprod/run_dotprod.sh for the DOTPROD part).
set -u
source "$(dirname "$0")/../env.sh"
O=$BUILD/random; D=$BUILD/dotprod
if ls "$D"/seed_*/t.hex > /dev/null 2>&1; then
  for d in "$D"/seed_*; do
    th=$(sym "$d/t.elf" tohost)
    ( cd "$d" && rm -f coverage.dat && "$O/obj/Vtb_trace" +hex=t.hex +tohost=$th +trace=cov_run.trace | grep -o 'RESULT [A-Z]*' )
  done | sort | uniq -c | sed 's/^/DOTPROD programs on coverage build: /'
fi
cd "$O"
verilator_coverage --write merged.dat seed_*/coverage.dat $(ls "$D"/seed_*/coverage.dat 2>/dev/null)
rm -rf annotated
verilator_coverage --annotate annotated --annotate-min 1 merged.dat | tail -2
echo "RTL lines never executed (testbench and harness memories excluded):"
for f in annotated/*.sv; do
  case $(basename "$f") in tb_trace.sv|im.sv|dm.sv) continue;; esac
  grep -n '^%000000' "$f" | sed "s|^|  $(basename "$f"):|" | cut -c1-120
done
