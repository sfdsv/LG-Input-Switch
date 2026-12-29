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
function Invoke-MockInputSwitch([string]$Name, [int]$ExpectedCode = 0, [int]$Value = 0, [int]$Number = 3) {
  Remove-Item -LiteralPath "$tmp\windows\result.txt" -ErrorAction SilentlyContinue
  $proc = Start-Process -FilePath $ahk -Wait -PassThru -ArgumentList ('/ErrorStdOut "' + "$tmp\windows\lg-switch.ahk" + '" ' + $Name)
  if ($ExpectedCode -eq 3) {
    if ($proc.ExitCode -ne 3 -or (Test-Path "$tmp\windows\result.txt")) { throw 'Ambiguous LG should block input' }
    return
  }
  if (!$Value) { $Value = @{mac=208; windows=144}[$Name] }
  if ($proc.ExitCode -ne $ExpectedCode -or (Get-Content "$tmp\windows\result.txt") -ne "--display $Number set input-alt $value") {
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
  Copy-Item "$root\windows\*.ahk" "$tmp\windows"
  # Keep the genuine display-list parser and replace only Windows hardware access.
  $probe = Get-Content "$tmp\windows\lg-probe.ahk" -Raw
  $mock = @'
Interfaces(device) {
    return device = "\\.\DISPLAY7" ? ["active"] : []
}
MonitorRows() {
    tech := FileExist(A_ScriptDir "\dp.local") ? 10 : 5
    row := {id:"active", serial:" test 123 ", tech:tech, edid:""}
    if FileExist(A_ScriptDir "\duplicate.local")
        return [row, {id:"duplicate", serial:"TEST123", tech:tech, edid:""}]
    return [row]
}
'@
  Set-Content "$tmp\windows\lg-probe.ahk" ($probe.Substring(0, $probe.IndexOf('Interfaces(device) {')) + $mock) -Encoding ascii
  Set-Content "$tmp\windows\monitor.local" 'TEST123 dp1 hdmi1' -Encoding ascii
  Add-Type -TypeDefinition @'
public class FakeDDC {
  public static int Main(string[] args) {
    if (args[0] == "display" && args[1] == "list") {
      System.Console.WriteLine(@"Display 1: Generic PnP Monitor");
      System.Console.WriteLine(@"  Device: \\.\DISPLAY1");
      System.Console.WriteLine(System.IO.File.Exists("renumber.local") ? "Display 6: LG" : "Display 3: LG");
      System.Console.WriteLine(@"  Device: \\.\DISPLAY7");
      return 0;
    }
    System.IO.File.WriteAllText("result.txt",string.Join(" ",args));
    return System.IO.File.Exists("fail.local") ? 23 : 0;
  }
}
'@ -OutputAssembly "$tmp\tools\winddc.exe" -OutputType ConsoleApplication
  # Validate HDMI 2 and bad checksums with synthetic CTA data.
  $cea = New-Object byte[] 256
  1..6 | ForEach-Object { $cea[$_] = 255 }
  $cea[8] = 30; $cea[9] = 109; $cea[126] = 1
  $cea[128] = 2; $cea[129] = 3; $cea[130] = 10; $cea[132] = 101
  $cea[133] = 3; $cea[134] = 12; $cea[136] = 32
  foreach ($start in 0,128) {
    $sum = ($cea[$start..($start+126)] | Measure-Object -Sum).Sum
    $cea[$start+127] = (256 - ($sum % 256)) % 256
  }
  $hex = [BitConverter]::ToString($cea).Replace('-','')
  $test = @'
#Requires AutoHotkey v2.0
#Include lg-monitor.ahk
if HDMIAddress("HEX") != "hdmi2" || HDMIAddress("BAD") != ""
    ExitApp(1)
'@
  Set-Content "$tmp\windows\cta.ahk" ($test.Replace('HEX',$hex).Replace('BAD',$hex.Substring(0,510) + '00')) -Encoding ascii
  $cta = Start-Process $ahk -Wait -PassThru -ArgumentList ('/ErrorStdOut "' + "$tmp\windows\cta.ahk" + '"')
  if ($cta.ExitCode) { throw 'CTA parsing failed' }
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
  Assert-MockTarget ''
  if ((Get-Content "$profileDir\input-lg-local") -cne 'TEST123 hdmi unknown') { throw 'Unexpected local record' }
  Set-Content "$profileDir\input-lg-peer" 'TEST123 dp1 edid' -Encoding ascii
  Invoke-MockInputSwitch 'windows'
  Assert-MockTarget ''
  Set-Content "$profileDir\input-lg-override" 'TEST123 hdmi1' -Encoding ascii
  Invoke-MockInputSwitch 'windows'
  Assert-MockTarget 'windows'
  Invoke-MockInputSwitch 'mac'
  Assert-MockTarget 'mac'
  Set-Content "$tmp\windows\renumber.local" '1'
  Set-Content "$profileDir\input-lg-override" 'TEST123 hdmi2' -Encoding ascii
  Invoke-MockInputSwitch 'windows' 0 145 6
  Assert-MockTarget 'windows'
  Set-Content "$profileDir\input-lg-peer" 'OTHER dp1 edid' -Encoding ascii
  Invoke-MockInputSwitch 'mac' 3
  Assert-MockTarget 'windows'
  Set-Content "$profileDir\input-lg-peer" 'TEST123 hdmi2 manual' -Encoding ascii
  Invoke-MockInputSwitch 'mac' 3
  Set-Content "$tmp\windows\duplicate.local" '1'
  Invoke-MockInputSwitch 'windows' 3
  if (Test-Path "$profileDir\input-lg-local") { throw 'Stale detection record' }
  Remove-Item "$tmp\windows\duplicate.local"
  Set-Content "$tmp\windows\dp.local" '1'
  Invoke-MockInputSwitch 'windows' 0 208 6
  Invoke-MockInputSwitch 'mac' 0 145 6
  Assert-MockTarget 'mac'
  Remove-Item "$tmp\windows\renumber.local","$tmp\windows\dp.local","$profileDir\input-lg-override"
  Set-Content "$profileDir\input-lg-peer" 'TEST123 dp1 edid' -Encoding ascii
  Set-Content "$profileDir\input-lg-override" 'TEST123 hdmi1' -Encoding ascii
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
