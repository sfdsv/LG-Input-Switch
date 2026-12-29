# Run after install.ps1. No hardware writes: the mock lives in an isolated directory.
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$ahk = Join-Path $root 'tools\ahk\AutoHotkey64.exe'
$tmp = Join-Path ([IO.Path]::GetTempPath()) ([guid]::NewGuid())
try {
  New-Item -ItemType Directory "$tmp\windows", "$tmp\tools" | Out-Null
  Copy-Item "$root\windows\lg-switch.ahk" "$tmp\windows"
  Set-Content "$tmp\windows\display.local" '3' -Encoding ascii
  Add-Type -TypeDefinition @'
public class FakeDDC {
  public static int Main(string[] args) {
    System.IO.File.WriteAllText("result.txt",string.Join(" ",args));
    return 0;
  }
}
'@ -OutputAssembly "$tmp\tools\winddc.exe" -OutputType ConsoleApplication
  foreach ($item in @{ mac=208; windows=144 }.GetEnumerator()) {
    $proc = Start-Process -FilePath $ahk -Wait -PassThru -ArgumentList ('/ErrorStdOut "' + "$tmp\windows\lg-switch.ahk" + '" ' + $item.Key)
    if ($proc.ExitCode -or (Get-Content "$tmp\windows\result.txt") -ne "--display 3 set input-alt $($item.Value)") {
      throw "Mapping failed for $($item.Key)"
    }
  }
  'Windows mapping passed'
} finally {
  Remove-Item -LiteralPath $tmp -Recurse -Force
}
