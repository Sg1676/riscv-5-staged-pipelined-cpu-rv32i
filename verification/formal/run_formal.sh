#!/bin/bash
# riscv-formal flow for this core.
# Needs: OSS CAD Suite on PATH (yosys with the slang plugin, sby, boolector, yices) and a
# riscv-formal checkout in $RISCV_FORMAL (results here: riscv-formal commit c992aa6).
# usage: run_formal.sh [parallel_jobs]
set -u
HERE=$(cd "$(dirname "$0")" && pwd)
source "$HERE/../env.sh"
: "${RISCV_FORMAL:?set RISCV_FORMAL to your riscv-formal checkout}"
C=$RISCV_FORMAL/cores/rv32i_5stage
J=${1:-$(nproc)}
rm -rf "$C"; mkdir -p "$C"
cp "$HERE/riscv-formal/checks.cfg" "$HERE/riscv-formal/wrapper.sv" "$C/"

# 1) elaborate the SystemVerilog verification copy (RVFI port) with slang into a Verilog netlist
SRCS=$(ls "$RTL"/*.sv | grep -v -E '/(im|dm|datapath_top)\.sv$' | tr '\n' ' ')
yosys -q -m slang -p "read_slang $HERE/rtl/datapath_top_rvfi.sv $HERE/rtl/dm_rvfi.sv $SRCS --top datapath_top_rvfi; \
      hierarchy -top datapath_top_rvfi; proc; flatten; opt_clean; write_verilog -noattr $C/core_netlist.v" \
      > "$C/elab.log" 2>&1 || { echo "ELABORATION FAILED"; tail -30 "$C/elab.log"; exit 1; }

# 2) generate the checks; the register-consistency check runs fastest with yices
cd "$C"
python3 ../../checks/genchecks.py > genchecks.log 2>&1 || { cat genchecks.log; exit 1; }
sed -i 's/^smtbmc boolector/smtbmc yices/' checks/reg_ch0.sby
echo "checks generated: $(ls checks/*.sby | wc -l)"
make -C checks -j"$J" -k > make.log 2>&1

# 3) summary
pass=0; fail=0; other=0
for d in checks/*/; do
  n=$(basename "$d")
  if   [ -f "$d/PASS" ]; then pass=$((pass+1)); echo "$n PASS"
  elif [ -f "$d/FAIL" ]; then fail=$((fail+1)); echo "$n FAIL"
  else other=$((other+1)); echo "$n NO_RESULT"
  fi
done > summary.txt
cat summary.txt
echo "TOTAL pass=$pass fail=$fail other=$other"
mkdir -p "$BUILD/formal" && cp summary.txt "$BUILD/formal/summary.txt"
