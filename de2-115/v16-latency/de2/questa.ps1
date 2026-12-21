# Run from v16-latency/de2. Requires Questa, Python with NumPy and Tcl.
param([string]$Python='python', [switch]$Compare, [string]$Data='../../../sw/data/MNIST/raw')
$ErrorActionPreference='Stop'
function Invoke-CheckedTool {
    param([string]$Program, [string[]]$Arguments)
    & $Program @Arguments
    if ($LASTEXITCODE -ne 0) { throw "$Program failed ($LASTEXITCODE)" }
}
Invoke-CheckedTool $Python @('-B','pack16.py')
if (!(Test-Path work)) { Invoke-CheckedTool vlib @('work') }
Invoke-CheckedTool vlog @('-timescale','1ns/1ps','-sv','tb.sv','batch.sv','dram.sv',
    'ip/ln12_cnn/*.sv','ip/rv_control/*.v','ip/rv_control/*.sv','schedule.sv',
    'memcheck.sv','check_tb.sv','ip/ln12_timing/ln12_clock.sv')
foreach ($unit in 'tb','check_tb','schedule') {
    Invoke-CheckedTool vsim @('-c','-t','1ps','-l',"$unit.log","work.$unit",'-do','run -all; quit -f')
    if (!(Select-String -Quiet '^# PASS ' "$unit.log")) { throw "$unit did not pass" }
}
Invoke-CheckedTool $Python @('-B','batch.py','--check')
Invoke-CheckedTool $Python @('-B','verify16.py')
Invoke-CheckedTool $Python @('-B','test_host.py')
if ($Compare) {
    Invoke-CheckedTool $Python @('-B','mnist16.py',$Data)
    & ./compare.ps1
}
