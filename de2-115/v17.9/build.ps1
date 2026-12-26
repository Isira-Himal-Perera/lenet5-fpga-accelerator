param([string]$QuartusRoot = 'C:\intelFPGA_lite\23.1std\quartus')
$ErrorActionPreference = 'Stop'
$env:Path = "$QuartusRoot\bin64;$QuartusRoot\bin;$QuartusRoot\sopc_builder\bin;$env:Path"
Push-Location $PSScriptRoot
try {
    py -3 prepare.py
    if ($LASTEXITCODE) { throw 'Preparation failed' }
    Set-Location project
    qsys-script '--search-path=./ip/ln12_timing,./ip/ln12_serial,./ip/ln12_display,./ip/scheduler,./ip/ln177_stream,$' --script=generate.tcl 2>&1 | Tee-Object generation.log
    if ($LASTEXITCODE -or (Select-String -Path generation.log -Pattern 'Error:') -or !(Test-Path lenet_v179.qsys)) { throw 'Generation failed' }
    quartus_sh --flow compile platform 2>&1 | Tee-Object compile.log
    if ($LASTEXITCODE) { throw 'Quartus failed' }
    Get-Content platform_output/platform.fit.summary,platform_output/platform.sta.summary
} finally { Pop-Location }
