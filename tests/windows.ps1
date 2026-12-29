# Run after install.ps1. No hardware writes: the mock lives in an isolated directory.
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$ahk = Join-Path $root 'tools\ahk\AutoHotkey64.exe'
$tmp = Join-Path ([IO.Path]::GetTempPath()) ([guid]::NewGuid())
$oldHome = $env:LANHUB_HOME
$env:LANHUB_HOME = "$tmp\isolated hub"
$profileDir = $env:LANHUB_HOME
$marker = "$profileDir\input-follow-lg"
$target = "$profileDir\input-target"
function Invoke-MockInputSwitch([string]$Name, [int]$ExpectedCode = 0) {
  $proc = Start-Process -FilePath $ahk -Wait -PassThru -ArgumentList ('/ErrorStdOut "' + "$tmp\windows\lg-switch.ahk" + '" ' + $Name)
  $value = @{mac=208; windows=144}[$Name]
  if ($proc.ExitCode -ne $ExpectedCode -or (Get-Content "$tmp\windows\result.txt") -ne "--display 3 set input-alt $value") {
    throw "Mapping failed for $Name (exit code $($proc.ExitCode))"
  }
}
function Assert-MockTarget([string]$Expected) {
  if ($Expected -eq '') {
    if (Test-Path $target) { throw 'Unexpected LANHub notification' }
  } elseif ([Text.Encoding]::UTF8.GetString([IO.File]::ReadAllBytes($target)) -cne $Expected) {
    throw "Expected raw UTF-8 LANHub notification $Expected"
  }
}
try {
  New-Item -ItemType Directory "$tmp\windows", "$tmp\tools", $profileDir | Out-Null
  Copy-Item "$root\windows\lg-switch.ahk" "$tmp\windows"
  Set-Content "$tmp\windows\display.local" '3' -Encoding ascii
  Add-Type -TypeDefinition @'
public class FakeDDC {
  public static int Main(string[] args) {
    System.IO.File.WriteAllText("result.txt",string.Join(" ",args));
    return System.IO.File.Exists("fail.local") ? 23 : 0;
  }
}
'@ -OutputAssembly "$tmp\tools\winddc.exe" -OutputType ConsoleApplication
  Invoke-MockInputSwitch 'mac'
  Assert-MockTarget ''
  Set-Content $marker 'windows' -Encoding ascii
  Invoke-MockInputSwitch 'windows'
  Assert-MockTarget ''
  Set-Content "$profileDir\input-share.json" '{}' -Encoding ascii
  Set-Content $marker 'mac' -Encoding ascii
  Invoke-MockInputSwitch 'mac'
  Assert-MockTarget ''
  Set-Content $marker 'windows' -Encoding ascii
  Invoke-MockInputSwitch 'windows'
  Assert-MockTarget 'windows'
  Invoke-MockInputSwitch 'mac'
  Assert-MockTarget 'mac'
  # Lock the destination to exercise failure cleanup without touching real data.
  $handle = [IO.File]::Open($target, 'Open', 'Read', 'None')
  try {
    Invoke-MockInputSwitch 'windows'
  } finally {
    $handle.Dispose()
  }
  Assert-MockTarget 'mac'
  if (Get-ChildItem $profileDir -Filter '*.tmp') { throw 'Leftover temporary file' }
  Set-Content "$tmp\windows\fail.local" 'fail' -Encoding ascii
  Invoke-MockInputSwitch 'windows' 23
  Assert-MockTarget 'mac'
  'Windows mapping and LANHub notifications passed'
} finally {
  $env:LANHUB_HOME = $oldHome
  Remove-Item -LiteralPath $tmp -Recurse -Force
}
