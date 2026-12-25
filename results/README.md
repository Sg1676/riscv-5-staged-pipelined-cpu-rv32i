# Results

Output summaries of the runs reported in the main README, produced by the scripts in this repository.

| File | Produced by | Summary |
|---|---|---|
| `act4_results.txt` | `verification/act4/run_act4.sh` | 39 / 39 ACT4 tests PASS, with cycle counts |
| `random_lockstep_1000_programs.txt` | `verification/random/run_random.sh 1 1000 3000` | 1,000 / 1,000 programs match Sail |
| `functional_coverage.txt` | `verification/random/coverage_report.py` | instruction and hazard-bin counts (138 / 138) |
| `rtl_line_coverage.txt` | `verification/random/line_coverage.sh` | RTL lines never executed (all unreachable) |
| `bug_reinjection.txt` | `verification/random/mutants.sh` | each re-injected bug is caught |
| `dotprod_in_core.txt` | `verification/dotprod/run_dotprod.sh` | 20 / 20 self-checking DOTPROD programs |
| `xsim_crosscheck.txt` | `verification/xsim/run_xsim.ps1`, `run_dotprod_unit_xsim.ps1` | xsim = Verilator; DOTPROD unit test 0 errors |
| `formal_riscv_formal.txt` | `verification/formal/run_formal.sh` | 44 / 44 riscv-formal checks PASS |
| `dhrystone.txt` | `benchmarks/dhrystone/run_dhrystone.sh` | cycles per run and DMIPS/MHz |
| `../fpga/reports/` | `fpga/fmax/fmax.tcl` | timing, utilisation and critical path at 14.5 ns |
