param([ValidateSet('originals','outrun-unlimited')]$Tree='outrun-unlimited',[switch]$SkipPackaging,[switch]$SkipDeployment)
$ErrorActionPreference='Stop'
Push-Location $PSScriptRoot
try {
  $flags=@($Tree)
  if($SkipPackaging){$flags+='--source-only'}
  python tools/project.py @flags
  if($LASTEXITCODE){throw "Build failed for $Tree"}
} finally { Pop-Location }
