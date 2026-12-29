[CmdletBinding()]
param([ValidateRange(1, 999)][int]$Display, [switch]$Startup)
$ErrorActionPreference = 'Stop'
$tools = Join-Path (Split-Path -Parent $PSScriptRoot) 'tools'
New-Item -ItemType Directory -Force $tools | Out-Null

function Get-VerifiedFile($Url, $File, $Hash) {
  if (!(Test-Path -LiteralPath $File)) {
    Invoke-WebRequest -UseBasicParsing -Uri $Url -OutFile $File
  }
  if ((Get-FileHash -LiteralPath $File -Algorithm SHA256).Hash -ne $Hash) {
    throw "SHA256 mismatch: $File"
  }
}
$ddc = Join-Path $tools 'winddc.exe'
$zip = Join-Path $tools 'AutoHotkey_2.0.36.zip'
Get-VerifiedFile 'https://github.com/choplin/winddc/releases/download/v2026.06.10/winddc.exe' $ddc 'ffa6fbe4518486e3ae760b55cd086f43eb6e66c4620095df89d6f2499322a902'
Get-VerifiedFile 'https://github.com/AutoHotkey/AutoHotkey/releases/download/v2.0.36/AutoHotkey_2.0.36.zip' $zip '1ee596f7ea09bef288de4576148b870ffc4a87927450efb0756e253d73fb545f'
$lines = & $ddc display list
$lines | Write-Output
if ($LASTEXITCODE -ne 0) { throw 'Cannot list displays' }
if (!$Display) { Write-Output 'Run again with -Display N to enable shortcuts.'; return }
if (!($lines -match "^Display ${Display}:")) { throw 'Display not listed' }
$ahk = Join-Path $tools 'ahk\AutoHotkey64.exe'
if (!(Test-Path $ahk)) { Expand-Archive -LiteralPath $zip -DestinationPath (Join-Path $tools 'ahk') -Force }
$script = Join-Path $PSScriptRoot 'lg-switch.ahk'
$arg = '"' + $script + '"'
$test = Start-Process -FilePath $ahk -ArgumentList "/ErrorStdOut /Validate $arg" -PassThru -Wait
if ($test.ExitCode) { throw 'AutoHotkey syntax check failed' }
Set-Content -Encoding ascii -Path (Join-Path $PSScriptRoot 'display.local') -Value $Display
if ($Startup) {
  $path = Join-Path ([Environment]::GetFolderPath('Startup')) 'LG Input Switch.lnk'
  $link = (New-Object -ComObject WScript.Shell).CreateShortcut($path)
  $link.TargetPath = $ahk
  $link.Arguments = $arg
  $link.Save()
}
Start-Process -FilePath $ahk -ArgumentList $arg
