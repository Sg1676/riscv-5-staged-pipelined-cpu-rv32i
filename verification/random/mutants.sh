#!/bin/bash
# Mutation check: put each of four real bugs (found and fixed during development) back into a copy
# of the RTL, one at a time, and confirm that the random lock-step regression catches it.
# usage: mutants.sh [seeds] [n_instr]
set -u
HERE=$(cd "$(dirname "$0")" && pwd)
source "$HERE/../env.sh"
SEEDS=${1:-5}; N=${2:-3000}
B=$BUILD/mutants; rm -rf "$B"; mkdir -p "$B"
mk() {  # <name> <sed expression applied to datapath_top.sv>
  mkdir -p "$B/$1/rtl"; cp "$RTL"/*.sv "$B/$1/rtl/"
  sed -i "$2" "$B/$1/rtl/datapath_top.sv"
  cmp -s "$B/$1/rtl/datapath_top.sv" "$RTL/datapath_top.sv" && { echo "$1: mutation did not apply"; exit 1; }
}
mk bug1_store_data_not_forwarded 's/rs2_data_mem   <= forward_b_val;/rs2_data_mem   <= rs2_data_ex;/'
mk bug2_lui_forwarded_wrong      "s/is_lui_ex ? 32'b0 : forward_a_val/forward_a_val/"
mk bug3_jalr_rs1_not_forwarded   's/(forward_a_val+imm_ex)&~32.b1/(rs1_data_ex+imm_ex)\&~32'"'"'b1/'
mkdir -p "$B/bug4_lbu_sign_extends/rtl" "$B/bug4_lbu_sign_extends/mem"; cp "$RTL"/*.sv "$B/bug4_lbu_sign_extends/rtl/"
sed "s/3'b100:  read_data = {24'b0, b};/3'b100:  read_data = {{24{b[7]}}, b};/" "$HARNESS/mem/dm.sv" \
  > "$B/bug4_lbu_sign_extends/mem/dm.sv"
for m in bug1_store_data_not_forwarded bug2_lui_forwarded_wrong bug3_jalr_rs1_not_forwarded bug4_lbu_sign_extends; do
  mem=$HARNESS/mem; [ -d "$B/$m/mem" ] && mem=$B/$m/mem
  r=$(bash "$HERE/run_random.sh" 1 "$SEEDS" "$N" "$B/$m/rtl" "$mem" "$B/$m/out" | tail -1)
  echo "$m: $r"
  f=$(ls "$B/$m/out"/seed_*/mismatch.txt 2>/dev/null | head -1); [ -n "$f" ] && sed -n '1,3p' "$f"
done
