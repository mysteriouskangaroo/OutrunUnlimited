param([ValidateSet('originals','outrun-unlimited')]$Tree='outrun-unlimited')
$ErrorActionPreference='Stop'
$root=Split-Path -Parent $PSScriptRoot
$cfg=Get-Content "$root/project.json" -Raw | ConvertFrom-Json
$out="$root/src/$Tree/build"
$report=Get-Content "$out/verification.json" -Raw | ConvertFrom-Json
if($report.mame -ne 'smoke passed' -or (Get-FileHash "$out/outrun.7z").Hash -ne $report.archive){throw 'Build the local package first'}
$play="$out/play"
New-Item -ItemType Directory -Force $play | Out-Null
Push-Location $play
try {
 & $cfg.mame outrun -noreadconfig -rompath $out -window -pluginspath (Join-Path (Split-Path $cfg.mame) 'plugins')
} finally { Pop-Location }
