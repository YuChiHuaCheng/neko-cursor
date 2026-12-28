$ErrorActionPreference = "Stop"
$Root = Split-Path -Parent $MyInvocation.MyCommand.Path
$OutDir = Join-Path $Root "bin"
New-Item -ItemType Directory -Force -Path $OutDir | Out-Null

$Csc = "C:\Windows\Microsoft.NET\Framework64\v4.0.30319\csc.exe"
if (-not (Test-Path $Csc)) {
  throw "Could not find .NET Framework 4.8 C# compiler at $Csc"
}

$OutExe = Join-Path $OutDir "NekoCursor-v1.3.0-Windows-x64.exe"
& $Csc /nologo /optimize+ /target:winexe /platform:x64 `
  /r:System.dll `
  /r:System.Drawing.dll `
  /r:System.Windows.Forms.dll `
  /r:System.Web.Extensions.dll `
  /out:$OutExe `
  (Join-Path $Root "CatCursor.cs")

if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
Write-Host "Built single-file native Windows executable: $OutExe"
