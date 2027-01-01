# SFX Solar Calculator - PC updater.
# Run by the "Open ... Calculator.bat" file before the calculator opens.
# 1. Reads the installed version from version.txt.
# 2. Checks the releases page on GitHub (5 second limit; silent when offline).
# 3. If a newer version exists, asks first. Only after "Yes" it downloads the new files,
#    checks each file's SHA-256 fingerprint, keeps a backup of the old files and swaps them in.
#    If anything fails, the old files are put back and the calculator opens as before.
# Your saved settings and quotes are kept: they live in the browser, not in these files.
param([switch]$Manual)

$ErrorActionPreference = 'Stop'
$Dir      = Split-Path -Parent $MyInvocation.MyCommand.Path
$Manifest = 'https://raw.githubusercontent.com/maickelzki/sunforgex-calculator-releases/main/pc/version.json'
# The releases page may be renamed from sunforgex-... to sfx-...: both names are accepted, and the old address keeps working.
$Allowed  = @('https://raw.githubusercontent.com/maickelzki/sunforgex-calculator-releases/',
              'https://github.com/maickelzki/sunforgex-calculator-releases/',
              'https://raw.githubusercontent.com/maickelzki/sfx-calculator-releases/',
              'https://github.com/maickelzki/sfx-calculator-releases/')
# The update list uses the first file names. A copy installed from the newer ZIP has the new names, so its own files are the ones replaced.
$NewName  = @{ 'SunForgeX-Calculator.html' = 'SFX-Calculator.html'; 'SunForgeX-Updater.ps1' = 'SFX-Updater.ps1' }
$Auto     = $env:SFX_UPDATE_AUTO   # test hook only: 'yes' or 'no' answers the question without a window

function Ask([string]$text, [string]$title) {
  if ($Auto) { Write-Host "ASK: $title | $text"; return ($Auto -eq 'yes') }
  Add-Type -AssemblyName System.Windows.Forms
  $r = [System.Windows.Forms.MessageBox]::Show($text, $title, 'YesNo', 'Information')
  return ($r -eq 'Yes')
}
function Tell([string]$text, [string]$title, [string]$icon = 'Information') {
  if ($Auto) { Write-Host "TELL: $title | $text"; return }
  Add-Type -AssemblyName System.Windows.Forms
  [void][System.Windows.Forms.MessageBox]::Show($text, $title, 'OK', $icon)
}
function LocalName([string]$name) {
  $n = $NewName[$name]
  if ($n -and (Test-Path (Join-Path $Dir $n))) { return $n }
  return $name
}
function NewerThan([string]$a, [string]$b) {
  $x = @($a -split '[^0-9]+' | Where-Object { $_ -ne '' } | ForEach-Object { [long]$_ })
  $y = @($b -split '[^0-9]+' | Where-Object { $_ -ne '' } | ForEach-Object { [long]$_ })
  for ($i = 0; $i -lt [Math]::Max($x.Count, $y.Count); $i++) {
    $p = if ($i -lt $x.Count) { $x[$i] } else { 0 }
    $q = if ($i -lt $y.Count) { $y[$i] } else { 0 }
    if ($p -ne $q) { return ($p -gt $q) }
  }
  return $false
}

try {
  [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
  $vf = Join-Path $Dir 'version.txt'
  $current = if (Test-Path $vf) { (Get-Content $vf -Raw).Trim() } else { '0' }

  try {
    $resp = Invoke-WebRequest -Uri $Manifest -UseBasicParsing -TimeoutSec 5 -Headers @{ 'Cache-Control' = 'no-cache' }
    $m = $resp.Content | ConvertFrom-Json
  } catch {
    if ($Manual) { Tell "Could not reach the update server. Check the internet connection and try again." 'SFX Solar Calculator update' 'Warning' }
    exit 0
  }

  $latest = [string]$m.version
  if (-not $latest -or -not (NewerThan $latest $current)) {
    if ($Manual) { Tell "You have the latest version ($current)." 'SFX Solar Calculator update' }
    exit 0
  }

  $notes = [string]$m.notes
  if ($notes.Length -gt 700) { $notes = $notes.Substring(0, 700) + '...' }
  $q = "SFX Solar Calculator $latest is available. You have $current.`n`n"
  if ($notes) { $q += "$notes`n`n" }
  $q += "Update now? It takes a few seconds. Your saved settings and quotes stay."
  if (-not (Ask $q 'SFX Solar Calculator update available')) { exit 0 }

  # Download everything first and check fingerprints before touching the installed files.
  $tmp = Join-Path ([IO.Path]::GetTempPath()) ('sfx-update-' + [guid]::NewGuid().ToString('N'))
  New-Item -ItemType Directory -Path $tmp | Out-Null
  $files = @($m.files)
  if ($files.Count -eq 0) { throw 'The update list is empty.' }
  foreach ($f in $files) {
    $name = [string]$f.name; $url = [string]$f.url; $sha = ([string]$f.sha256).ToLower()
    if ($name -notmatch '^[A-Za-z0-9 ._-]+\.(html|txt|ps1)$' -or $name.Contains('..')) { throw "Blocked file name: $name" }
    if (-not ($Allowed | Where-Object { $url.StartsWith($_) })) { throw "Blocked download address for $name" }
    if ($sha -notmatch '^[0-9a-f]{64}$') { throw "Missing fingerprint for $name" }
    $out = Join-Path $tmp $name
    Invoke-WebRequest -Uri $url -OutFile $out -UseBasicParsing -TimeoutSec 120
    $got = (Get-FileHash -Path $out -Algorithm SHA256).Hash.ToLower()
    if ($got -ne $sha) { throw "Download check failed for $name. Nothing was changed." }
  }

  # Swap in the new files, keeping a backup of each old one.
  $bak = Join-Path $Dir 'backup'
  New-Item -ItemType Directory -Path $bak -Force | Out-Null
  $done = @()
  try {
    foreach ($f in $files) {
      $name = LocalName ([string]$f.name)
      $dst = Join-Path $Dir $name
      if (Test-Path $dst) { Copy-Item $dst (Join-Path $bak $name) -Force }
      Copy-Item (Join-Path $tmp ([string]$f.name)) $dst -Force
      $done += $name
    }
    Set-Content -Path $vf -Value $latest -Encoding ASCII
  } catch {
    foreach ($name in $done) {
      $b = Join-Path $bak $name
      if (Test-Path $b) { Copy-Item $b (Join-Path $Dir $name) -Force }
    }
    throw "Could not replace the files ($($_.Exception.Message)). The old version was restored."
  } finally {
    Remove-Item $tmp -Recurse -Force -ErrorAction SilentlyContinue
  }
  Tell "SFX Solar Calculator is now version $latest." 'SFX Solar Calculator updated'
} catch {
  Tell ("The update did not finish: " + $_.Exception.Message + "`n`nThe calculator will open with your current version.") 'SFX Solar Calculator update' 'Warning'
}
exit 0
