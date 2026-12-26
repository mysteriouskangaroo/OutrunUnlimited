param([switch]$SourceOnly)
$ErrorActionPreference='Stop'
Push-Location (Split-Path -Parent $PSScriptRoot)
try {
 New-Item -Force -ItemType Directory build | Out-Null
 $asm='build/vasmm68k_mot.exe'
 if(!(Test-Path $asm)){
  $zip='build/amiga.zip'
  $url='https://github.com/prb28/vscode-amiga-assembly/releases/download/1.9.1/amiga-assembly-1.9.1.vsix'
  if(!(Test-Path $zip)){Invoke-WebRequest -UseBasicParsing $url -OutFile $zip}
  if((Get-FileHash $zip).Hash -ne '6E20B4B097383E0E6A75D3CB7A7719DEFA47C9BAC7DD7BF61852F5FFA7589D9E'){throw 'Unexpected extension package'}
  Add-Type -AssemblyName System.IO.Compression.FileSystem
  $file=[IO.Compression.ZipFile]::OpenRead((Resolve-Path $zip).Path)
  try {
   $entry=$file.GetEntry('extension/resources/bin/win32/vasmm68k_mot.exe')
   [IO.Compression.ZipFileExtensions]::ExtractToFile($entry,(Join-Path $PWD $asm))
  } finally { $file.Dispose() }
 }
 if((Get-FileHash $asm).Hash -ne 'DD5494256DB55BD961F484561D6815A6C88D28385F3730107BD910AF1D4D179F'){throw 'Unexpected assembler'}
 if(!$SourceOnly){
  python -m pip install --target build/vendor -r requirements.txt
  if($LASTEXITCODE){throw 'Local dependencies failed'}
 }
} finally { Pop-Location }
