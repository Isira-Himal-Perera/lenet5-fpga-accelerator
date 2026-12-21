$ErrorActionPreference='Stop'
foreach ($version in 'v16','v15') {
  $src=if($version -eq 'v15'){'../../v15-batch/de2'}else{'.'}
  $dir="simulation/$version"
  New-Item -Force -ItemType Directory $dir | Out-Null
  Copy-Item -Recurse -Force "$src/rom" -Destination $dir
  New-Item -ItemType Directory -Force simulation/sw | Out-Null
  Copy-Item -Recurse -Force ../sw/export simulation/sw
  Copy-Item vectors.log,tb.sv,bench.svh,"$src/batch.sv","$src/dram.sv" -Destination $dir
  Copy-Item "$src/ip/ln12_cnn/*.sv","$src/ip/rv_control/*.v","$src/ip/rv_control/*.sv" -Destination $dir
  Push-Location $dir
  try {
    if(!(Test-Path work)){vlib work}
    vlog -timescale 1ns/1ps -sv +define+LATENCY_BENCH *.sv *.v *> build.log
    if($LASTEXITCODE){Get-Content build.log -Tail 12; throw "Compile $version"}
    vsim -c -t 1ps work.tb -do 'run -all; quit -f' *> bench.log
    Get-Content bench.log -Tail 7
    if(!(Select-String 'PASS 116' bench.log)){throw "Failed $version"}
  } finally { Pop-Location }
}
