# Create a Vivado project for the core (Basys3 by default) with the RTL, the testbenches and the
# sample program, run the top-level behavioural simulation and synthesis as a smoke test.
# usage (from the repo root):
#   vivado -mode batch -source fpga/create_project.tcl [-tclargs <part> [board_part]]
# The project is created in build/vivado/riscv_cpu.
set root [file normalize "[file dirname [info script]]/.."]
set part  [expr {[llength $argv] > 0 ? [lindex $argv 0] : "xc7a35tcpg236-1"}]
set board [expr {[llength $argv] > 1 ? [lindex $argv 1] : "digilentinc.com:basys3:part0:1.2"}]
set proj_dir "$root/build/vivado"

create_project riscv_cpu $proj_dir -part $part -force
if {[catch {set_property board_part $board [current_project]} err]} {
    puts "NOTE: board part $board not installed, using the part only"
}
set_property target_language Verilog [current_project]
set_property simulator_language Mixed [current_project]

# design sources + the program loaded by im.sv ($readmemh "program.hex")
add_files -fileset sources_1 [lsort [glob $root/rtl/*.sv]]
add_files -fileset sources_1 $root/sw/program.hex
set_property file_type {Memory Initialization Files} [get_files program.hex]
set_property file_type SystemVerilog [get_files -of_objects [get_filesets sources_1] *.sv]
set_property top datapath_top [get_filesets sources_1]

# simulation sources
add_files -fileset sim_1 [concat $root/tb/tb_datapath_top.sv [lsort [glob $root/tb/unit/*.sv]]]
set_property file_type SystemVerilog [get_files -of_objects [get_filesets sim_1] *.sv]
set_property top tb_datapath_top [get_filesets sim_1]
update_compile_order -fileset sources_1
update_compile_order -fileset sim_1

# smoke test 1: top-level behavioural simulation (runs sw/program.hex, self-checks the registers)
launch_simulation -simset sim_1 -mode behavioral
run all
close_sim

# smoke test 2: synthesis
launch_runs synth_1 -jobs 4
wait_on_run synth_1
puts "SYNTH_STATUS [get_property STATUS [get_runs synth_1]]"
close_project
