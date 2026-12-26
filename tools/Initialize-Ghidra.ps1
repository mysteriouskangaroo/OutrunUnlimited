param([string]$Tree='originals')
$ErrorActionPreference='Continue'
$root=Split-Path -Parent $PSScriptRoot
Set-Location $root
$cfg=Get-Content project.json -Raw | ConvertFrom-Json
$headless=Join-Path $cfg.ghidra 'support/analyzeHeadless.bat'
$env:JAVA_TOOL_OPTIONS="-Duser.home=$root\build"
foreach ($cpu in 'main','sub'){
 $out="$root\src\$Tree\build"
 $anchors="$out\anchors.tsv"
 Get-Content "$root\tools\anchors.tsv" | Set-Content -Encoding ascii $anchors
 if($Tree -eq 'outrun-unlimited'){
  Get-Content "$root\tools\variation.tsv" | Add-Content -Encoding ascii $anchors
 }
 $img="$out\$cpu.bin"
 $log="$out\ghidra-$cpu.log"
 & $headless "$root\src\$Tree\ghidra" OutRun -import $img -overwrite -loader BinaryLoader -loader-baseAddr 0 -processor '68000:BE:32:MC68020' -scriptPath "$root\tools" -preScript SeedOutRun.java -postScript AnnotateOutRun.java $anchors $cpu -analysisTimeoutPerFile 180 *> $log
 if($LASTEXITCODE -or !(Select-String -Path $log -Pattern "OutRun anchors applied [1-9]" -Quiet) -or (Select-String -Path $log -Pattern '^ERROR|timed out|REPORT SCRIPT ERROR' -Quiet)){Get-Content $log -Tail 15; throw "Import failed $cpu"}
 Get-Content $log -Tail 5
}


