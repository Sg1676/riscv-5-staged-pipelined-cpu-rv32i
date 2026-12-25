# DOTPROD unit test in Vivado xsim: mult8x8 for all 65,536 signed pairs + 200,000 random DOTPRODs
# through the real exu (alu_op = 11).
# usage (PowerShell, repo root):  .\verification\dotprod\run_dotprod_unit_xsim.ps1 [-VivadoBin C:\Xilinx\2025.1\Vivado\bin]
param([string]$VivadoBin = "C:\Xilinx\2025.1\Vivado\bin")
$Root = (Resolve-Path "$PSScriptRoot\..\..").Path
$b    = "$Root\build\xsim\dotprod_unit"
New-Item -ItemType Directory -Force $b | Out-Null
Push-Location $b
Remove-Item Env:NoDefaultCurrentDirectoryInExePath -ErrorAction SilentlyContinue   # xsim's .bat files need it unset
$mods = "mult8x8","pp_array","ppg","pp_gen","wallace_red","dotprod","exu","alu_control","adder_unit",
        "kogge_stone_32","gp_cell","combine_cell","logic_unit","shifter_unit","barrel_shifter",
        "right_shifter","compare_unit","fa","ha"
$files = @("$PSScriptRoot\tb_dotprod_unit.sv") + ($mods | ForEach-Object { "$Root\rtl\$_.sv" })
& "$VivadoBin\xvlog.bat" -sv @files | Out-File xvlog_out.txt
if ($LASTEXITCODE) { Select-String -Path xvlog_out.txt -Pattern ERROR; Pop-Location; exit 1 }
& "$VivadoBin\xelab.bat" tb_dotprod_unit -s dot_sim | Out-File xelab_out.txt
if ($LASTEXITCODE) { Select-String -Path xelab_out.txt -Pattern ERROR; Pop-Location; exit 1 }
& "$VivadoBin\xsim.bat" dot_sim -R -log run.log | Out-Null
Select-String -Path run.log -Pattern "UNIT_RESULT|MISMATCH" | Select-Object -First 10 | ForEach-Object { $_.Line }
Pop-Location
