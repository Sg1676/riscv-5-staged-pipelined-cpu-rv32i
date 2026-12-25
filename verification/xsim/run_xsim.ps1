# Cross-check in Vivado xsim (batch mode): re-run 5 ACT4 tests and every Dhrystone build produced by the
# Verilator flows, and compare results, cycle counts and the Dhrystone memory dump with Verilator.
# Run verification/act4/run_act4.sh and benchmarks/dhrystone/run_dhrystone.sh first (they write build\).
# usage (PowerShell, repo root):  .\verification\xsim\run_xsim.ps1 [-VivadoBin C:\Xilinx\2025.1\Vivado\bin]
param([string]$VivadoBin = "C:\Xilinx\2025.1\Vivado\bin")
$ErrorActionPreference = "Stop"
$Root = (Resolve-Path "$PSScriptRoot\..\..").Path
$B    = "$Root\build"
$H    = "$Root\verification\act4\harness"
$Core = Get-ChildItem "$Root\rtl\*.sv" | Where-Object { $_.Name -notin @("im.sv","dm.sv") } | ForEach-Object { $_.FullName }
Remove-Item Env:NoDefaultCurrentDirectoryInExePath -ErrorAction SilentlyContinue   # xsim's .bat files need it unset
function Slash($p) { $p.Replace('\','/') }   # xsim plusargs pass through Tcl: use forward slashes

function Build-Snapshot($dir, $top, $tb) {
    New-Item -ItemType Directory -Force $dir | Out-Null; Push-Location $dir
    & "$VivadoBin\xvlog.bat" -sv $tb "$H\mem\im.sv" "$H\mem\dm.sv" @Core | Out-File xvlog_out.txt
    if ($LASTEXITCODE) { Get-Content xvlog_out.txt -Tail 30; throw "xvlog failed" }
    & "$VivadoBin\xelab.bat" $top -s "${top}_sim" -timescale 1ns/1ps | Out-File xelab_out.txt
    if ($LASTEXITCODE) { Get-Content xelab_out.txt -Tail 30; throw "xelab failed" }
    Pop-Location
}

# ---- ACT4 tests ----
$sa = "$B\xsim\act4"; Build-Snapshot $sa "tb_act4" "$H\tb_act4.sv"
$tohost = @{}; Get-Content "$B\act4\tohost.txt" | ForEach-Object { $p = $_ -split ' '; $tohost[$p[0]] = $p[1] }
$rows = foreach ($t in "I-add-00","I-lui-00","I-jalr-00","I-sb-00","I-beq-00") {
    $d = "$B\act4\$t"
    Push-Location $sa
    & "$VivadoBin\xsim.bat" tb_act4_sim -R -testplusarg "`"hex=$(Slash $d)/$t.hex`"" -testplusarg "`"tohost=$($tohost[$t])`"" -log "$d\xsim.log" | Out-Null
    Pop-Location
    $x = (Select-String -Path "$d\xsim.log" -Pattern "RESULT \S+ cycles=\d+").Matches.Value
    $v = (Select-String -Path "$d\sim.log"  -Pattern "RESULT \S+ cycles=\d+").Matches.Value
    [pscustomobject]@{ Test = $t; xsim = $x; Verilator = $v; Match = ($x -eq $v) }
}
$rows | Format-Table -AutoSize | Out-String -Width 160

# ---- Dhrystone ----
$sd = "$B\xsim\dhry"; Build-Snapshot $sd "tb_dhry" "$Root\benchmarks\dhrystone\tb_dhry.sv"
foreach ($d in Get-ChildItem "$B\dhrystone" -Directory | Where-Object Name -like "gcc*") {
    $halt = ((Select-String -Path "$($d.FullName)\nm.txt" -Pattern ' rvmodel_halt_loop$').Line -split ' ')[0]
    $db   = ((Get-Content "$($d.FullName)\data_dump.txt" -TotalCount 1) -split ' ')[0]
    $xd   = "$($d.FullName)\xsim"; New-Item -ItemType Directory -Force $xd | Out-Null
    Push-Location $sd
    & "$VivadoBin\xsim.bat" tb_dhry_sim -R -testplusarg "`"hex=$(Slash $d.FullName)/dhry.hex`"" -testplusarg "`"halt=$halt`"" `
        -testplusarg "`"db=$db`"" -testplusarg "`"de=001FF000`"" -log "$xd\xsim.log" | Out-Null
    Move-Item -Force data_dump.txt "$xd\data_dump.txt"
    Pop-Location
    $xc = (Select-String -Path "$xd\xsim.log" -Pattern "CYCLES_MEASURED \d+").Matches.Value
    $vc = (Select-String -Path "$($d.FullName)\sim.log" -Pattern "CYCLES_MEASURED \d+").Matches.Value
    # The register file has no reset: registers never written are X in xsim but 0 in Verilator. Dhrystone's
    # start-up code saves such registers on the stack, so a byte that is X in xsim and 0 in Verilator counts
    # as equal; every other byte must match exactly.
    $xa = Get-Content "$xd\data_dump.txt"; $va = Get-Content "$($d.FullName)\data_dump.txt"; $bad = 0; $xz = 0
    for ($i = 0; $i -lt $va.Count; $i++) {
        if ($xa[$i] -eq $va[$i]) { continue }
        $ok = $xa[$i].Length -eq $va[$i].Length
        for ($k = 0; $ok -and $k -lt $va[$i].Length; $k++) {
            if ($xa[$i][$k] -ne $va[$i][$k] -and -not ($xa[$i][$k] -eq 'x' -and $va[$i][$k] -eq '0')) { $ok = $false }
        }
        if ($ok) { $xz++ } else { $bad++ }
    }
    $same = "$($bad -eq 0) ($bad mismatches; $xz words X-vs-0 from never-written registers)"
    "{0,-12} xsim: {1,-24} verilator: {2,-24} memory dump identical: {3}" -f $d.Name, $xc, $vc, $same
}
