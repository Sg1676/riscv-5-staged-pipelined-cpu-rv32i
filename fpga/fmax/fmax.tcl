# Fmax of the core: out-of-context synthesis + place + phys_opt + route, Vivado batch (non-project).
# usage (from the repo root):
#   vivado -mode batch -source fpga/fmax/fmax.tcl -tclargs <period_ns> [part]
#   default part: xc7z020clg400-1 (PYNQ-Z2); e.g. xc7a35tcpg236-1 for Basys3
# Fmax = 1000 / (period - WNS) MHz.
#
# datapath_top_fmax.sv / im_fmax.sv are measurement-only copies: datapath_top has no outputs (synthesis
# would remove the whole core) and im.sv holds a fixed program (synthesis would constant-fold the
# decoder). The copies add one output (WB write data) and a write port on the same 128-word
# instruction memory; all pipeline logic is the same as rtl/datapath_top.sv.
set period [lindex $argv 0]
set part   [expr {[llength $argv] > 1 ? [lindex $argv 1] : "xc7z020clg400-1"}]
set here   [file dirname [file normalize [info script]]]
set root   [file normalize "$here/../.."]
set out    "$root/build/fmax/${part}_${period}ns"
file mkdir $out

foreach f [glob $root/rtl/*.sv] {
    if {[file tail $f] in {im.sv datapath_top.sv}} continue
    read_verilog -sv $f
}
read_verilog -sv "$here/im_fmax.sv"
read_verilog -sv "$here/datapath_top_fmax.sv"

synth_design -top datapath_top_fmax -part $part -mode out_of_context
create_clock -name clk -period $period [get_ports clk]
opt_design
place_design
phys_opt_design
route_design

report_timing_summary -max_paths 10 -file "$out/timing_summary.rpt"
report_utilization -file "$out/utilization.rpt"
report_timing -max_paths 1 -nworst 1 -path_type full -file "$out/critical_path.rpt"

set wns  [get_property SLACK [get_timing_paths -max_paths 1 -nworst 1 -setup]]
set fmax [expr {1000.0 / ($period - $wns)}]
set fh [open "$out/fmax.txt" w]
puts $fh "part=$part period_ns=$period wns_ns=$wns fmax_mhz=[format %.2f $fmax]"
close $fh
puts "FMAX_RESULT part=$part period_ns=$period wns_ns=$wns fmax_mhz=[format %.2f $fmax]"
