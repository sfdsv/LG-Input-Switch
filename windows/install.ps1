[CmdletBinding()]
param(
  [ValidateRange(1, 999)][int]$Display,
  [switch]$Auto,
  [ValidateSet('auto','dp1','hdmi1','hdmi2')][string]$MacPort,
  [ValidateSet('auto','dp1','hdmi1','hdmi2')][string]$WindowsPort,
  [switch]$Startup
)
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
if (!$Display -and !$Auto) { Write-Output 'Run again with -Auto or -Display N to bind the LG serial.'; return }
if ($Display -and !($lines -match "^Display ${Display}:")) { throw 'Display not listed' }
$ahk = Join-Path $tools 'ahk\AutoHotkey64.exe'
if (!(Test-Path $ahk)) { Expand-Archive -LiteralPath $zip -DestinationPath (Join-Path $tools 'ahk') -Force }
$script = Join-Path $PSScriptRoot 'lg-switch.ahk'
$arg = '"' + $script + '"'
$test = Start-Process -FilePath $ahk -ArgumentList "/ErrorStdOut /Validate $arg" -PassThru -Wait
if ($test.ExitCode) { throw 'AutoHotkey syntax check failed' }
# Resolve the current number once, then bind only the alphanumeric EDID serial.
$proc = New-Object Diagnostics.Process
$proc.StartInfo.FileName = $ahk
$proc.StartInfo.Arguments = '/ErrorStdOut "' + (Join-Path $PSScriptRoot 'lg-detect.ahk') + '"'
if ($Display) { $proc.StartInfo.Arguments += " $Display" }
$proc.StartInfo.UseShellExecute = $false
$proc.StartInfo.RedirectStandardOutput = $true
$proc.StartInfo.RedirectStandardError = $true
[void]$proc.Start()
$record = $proc.StandardOutput.ReadToEnd().Trim()
$why = $proc.StandardError.ReadToEnd()
$proc.WaitForExit()
if ($proc.ExitCode -or $record -cnotmatch '^([A-Z0-9._-]+) (dp1|hdmi[12]?|unknown) (edid|unknown)$') {
  throw "No unique LG monitor. Use -Display N in a desktop session. $why"
}
$serial = $record.Split(' ')[0]
$profilePath = Join-Path $PSScriptRoot 'monitor.local'
$previous = @('','auto','auto')
if (Test-Path -LiteralPath $profilePath) {
  $prior = (Get-Content -LiteralPath $profilePath -Raw).Trim()
  if ($prior -cmatch "^$([Regex]::Escape($serial)) (auto|dp1|hdmi[12]) (auto|dp1|hdmi[12])$") {
    $previous = $prior.Split(' ')
  }
} elseif (Test-Path -LiteralPath (Join-Path $PSScriptRoot 'display.local')) {
  Write-Warning 'Migrating the old DP1/HDMI1 shortcut profile. Recalibrate if cables changed.'
  $previous = @('','dp1','hdmi1')
}
if (!$MacPort) { $MacPort = $previous[1] }
if (!$WindowsPort) { $WindowsPort = $previous[2] }
if ($MacPort -ne 'auto' -and $MacPort -eq $WindowsPort) { throw 'The two computers cannot use the same port' }
Set-Content -LiteralPath $profilePath -Encoding ascii -Value "$serial $($MacPort.ToLowerInvariant()) $($WindowsPort.ToLowerInvariant())"
Write-Output "LG probe: $record"

if ($Startup) {
  $path = Join-Path ([Environment]::GetFolderPath('Startup')) 'LG Input Switch.lnk'
  $link = (New-Object -ComObject WScript.Shell).CreateShortcut($path)
  $link.TargetPath = $ahk
  $link.Arguments = $arg
  $link.Save()
}
Start-Process -FilePath $ahk -ArgumentList $arg
