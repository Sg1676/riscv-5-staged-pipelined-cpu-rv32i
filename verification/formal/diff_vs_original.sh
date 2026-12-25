#!/bin/bash
# Show that the formal verification copy changes no pipeline logic: diff the design's module body
# against the RVFI copy with its extra ports and appended observation-only RVFI block removed.
# Expected differences: the port list, im -> instruction port, dm -> dm_rvfi, whitespace.
cd "$(dirname "$0")/../.."
T=$(mktemp -d)
awk '/^module datapath_top\(/{p=1} p' rtl/datapath_top.sv > "$T/orig.sv"
awk '/^module datapath_top_rvfi/{p=1} p' verification/formal/rtl/datapath_top_rvfi.sv \
  | awk '/RVFI: observation-only logic/{exit} {print}' | sed '$d' > "$T/rvfi.sv"
echo "=== rtl/datapath_top.sv  vs  verification/formal/rtl/datapath_top_rvfi.sv (pipeline part)"
diff "$T/orig.sv" "$T/rvfi.sv"
echo "=== rtl/dm.sv vs dm_rvfi.sv: load select / extend logic"
diff <(awk '/loads: pick/{p=1} p' rtl/dm.sv) <(awk '/loads: pick/{p=1} p' verification/formal/rtl/dm_rvfi.sv)
rm -rf "$T"
