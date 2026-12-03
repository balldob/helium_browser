# Helium for Windows - a private, good-looking browser built on the Firefox engine.
#
# Downloads official Firefox ESR from Mozilla on first run, unpacks it as a
# portable copy (no installer, no admin rights), applies Helium's layer from
# .\runtime and launches it with Helium's own profile.
#
# Usage: helium.cmd [options] [URL...]   (helium.cmd --help for options)
# Works with Windows PowerShell 5.1 (built into Windows 10/11) and PowerShell 7.

$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'   # Invoke-WebRequest is far faster without the progress bar
[Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12

$HeliumVersion = '0.1.0'
$SrcDir = $PSScriptRoot
$OverlayDir = Join-Path $SrcDir 'runtime'
$Product = if ($env:HELIUM_FIREFOX_PRODUCT) { $env:HELIUM_FIREFOX_PRODUCT } else { 'firefox-esr-latest-ssl' }
$LangCode = if ($env:HELIUM_LANG) { $env:HELIUM_LANG } else { 'en-US' }
$HeliumHome = if ($env:HELIUM_HOME) { $env:HELIUM_HOME } else { Join-Path $env:LOCALAPPDATA 'Helium' }
$ProfileDir = if ($env:HELIUM_PROFILE) { $env:HELIUM_PROFILE } else { Join-Path $HeliumHome 'profile' }
$InstallDir = Join-Path $HeliumHome 'firefox'
$FirefoxExe = Join-Path $InstallDir 'firefox.exe'
$IconFile = Join-Path $SrcDir 'assets\icons\helium.ico'

function Write-Log([string]$Message) {
  Write-Host -NoNewline -ForegroundColor DarkYellow 'helium: '
  Write-Host $Message
}

function Stop-Helium([string]$Message) {
  Write-Host -ForegroundColor Red "helium: $Message"
  exit 1
}

function Show-Usage {
  @"
Helium $HeliumVersion - a private browser built on the Firefox engine.

Usage: helium [options] [URL...]

Options:
  --private            Open a private window
  --setup              Download Firefox and set up Helium (done automatically on first run)
  --update             Re-download the latest Firefox ESR and re-apply Helium
  --install-shortcut   Add Helium to the Start menu and desktop
  --reset-profile      Delete Helium's profile (bookmarks, history, logins!) and start fresh
  --uninstall          Remove the downloaded engine, Helium's profile and shortcuts
  --where              Print where Helium keeps its files
  --version            Print Helium and engine versions
  -h, --help           Show this help

Any other options are passed to Firefox (e.g. --new-window, --kiosk).

Environment:
  HELIUM_HOME          Data directory (default: $HeliumHome)
  HELIUM_PROFILE       Profile directory (default: HELIUM_HOME\profile)
  HELIUM_LANG          Firefox language to download, e.g. de, fr, pt-BR (default: en-US)
  HELIUM_FIREFOX_PRODUCT  Mozilla product to download (default: firefox-esr-latest-ssl;
                       use firefox-latest-ssl for the regular release channel)
"@
}

function Get-DownloadOs {
  $arch = $env:PROCESSOR_ARCHITECTURE
  if ($env:PROCESSOR_ARCHITEW6432) { $arch = $env:PROCESSOR_ARCHITEW6432 }  # 32-bit PowerShell on 64-bit Windows
  switch ($arch) {
    'AMD64' { return 'win64' }
    'ARM64' { return 'win64-aarch64' }
    'x86' { return 'win' }
    default { Stop-Helium "unsupported CPU architecture $arch" }
  }
}

# Mozilla's full installer is a 7-Zip self-extracting archive. Cut the 7z
# payload out of the .exe so it can be unpacked without running the installer.
function Get-SevenZipPayload([string]$SetupExe, [string]$OutFile) {
  $bytes = [IO.File]::ReadAllBytes($SetupExe)
  $scan = [Math]::Min($bytes.Length, 16MB)
  $latin1 = [Text.Encoding]::GetEncoding(28591)
  $head = $latin1.GetString($bytes, 0, $scan)
  $signature = $latin1.GetString([byte[]](0x37, 0x7A, 0xBC, 0xAF, 0x27, 0x1C))
  $offset = $head.IndexOf($signature, [StringComparison]::Ordinal)
  if ($offset -lt 0) { return $false }
  $stream = [IO.File]::Create($OutFile)
  try { $stream.Write($bytes, $offset, $bytes.Length - $offset) } finally { $stream.Dispose() }
  return $true
}

function Expand-FirefoxInstaller([string]$SetupExe, [string]$WorkDir) {
  # Native tools write progress to stderr; with 'Stop', Windows PowerShell 5.1
  # would turn that into an exception, so rely on exit codes here instead.
  $ErrorActionPreference = 'Continue'
  $outDir = Join-Path $WorkDir 'unpacked'
  New-Item -ItemType Directory -Force -Path $outDir | Out-Null

  # 1. Windows 10 (1803+) and 11 ship tar.exe (libarchive), which reads 7z.
  #    Use the system copy explicitly: Git for Windows puts GNU tar on PATH.
  $tar = Join-Path $env:SystemRoot 'System32\tar.exe'
  $archive = Join-Path $WorkDir 'firefox.7z'
  if ((Test-Path $tar) -and (Get-SevenZipPayload $SetupExe $archive)) {
    & $tar -xf $archive -C $outDir 2>&1 | Out-Null
    if ($LASTEXITCODE -eq 0 -and (Test-Path (Join-Path $outDir 'core\firefox.exe'))) {
      return (Join-Path $outDir 'core')
    }
  }

  # 2. 7-Zip, if the user has it.
  $sevenZip = @(
    (Get-Command 7z.exe -ErrorAction SilentlyContinue | Select-Object -ExpandProperty Source),
    (Join-Path $env:ProgramFiles '7-Zip\7z.exe')
  ) | Where-Object { $_ -and (Test-Path $_) } | Select-Object -First 1
  if ($sevenZip) {
    & $sevenZip x -y "-o$outDir" $SetupExe 2>&1 | Out-Null
    if ($LASTEXITCODE -eq 0 -and (Test-Path (Join-Path $outDir 'core\firefox.exe'))) {
      return (Join-Path $outDir 'core')
    }
  }

  Stop-Helium 'could not unpack the Firefox installer. Update Windows (tar.exe) or install 7-Zip, then run: helium --setup'
}

function Install-Engine {
  $os = Get-DownloadOs
  $url = "https://download.mozilla.org/?product=$Product&os=$os&lang=$LangCode"
  $work = Join-Path ([IO.Path]::GetTempPath()) ('helium-setup-' + [guid]::NewGuid().ToString('N'))
  New-Item -ItemType Directory -Force -Path $work | Out-Null
  try {
    $setup = Join-Path $work 'firefox-setup.exe'
    Write-Log "downloading Firefox engine ($Product, $os, $LangCode)..."
    try {
      Invoke-WebRequest -Uri $url -OutFile $setup -UseBasicParsing
    } catch {
      Stop-Helium "download failed: $url ($($_.Exception.Message))"
    }

    # Only ever unpack a build that Mozilla signed.
    $signature = Get-AuthenticodeSignature -FilePath $setup
    if ($signature.Status -ne 'Valid' -or $signature.SignerCertificate.Subject -notmatch 'O=Mozilla Corporation') {
      Stop-Helium "the downloaded file is not a valid Mozilla-signed installer ($($signature.Status))"
    }

    Write-Log 'unpacking...'
    $core = Expand-FirefoxInstaller $setup $work
    New-Item -ItemType Directory -Force -Path $HeliumHome | Out-Null
    if (Test-Path $InstallDir) {
      try {
        Remove-Item -Recurse -Force $InstallDir
      } catch {
        Stop-Helium 'could not replace the engine. Close Helium and try again.'
      }
    }
    Move-Item -Path $core -Destination $InstallDir
  } finally {
    Remove-Item -Recurse -Force $work -ErrorAction SilentlyContinue
  }
  Set-HeliumOverlay
  $version = (Get-Item $FirefoxExe).VersionInfo.ProductVersion
  Write-Log "installed Firefox $version as Helium's engine"
}

# Copy Helium's layer (autoconfig, policies, theme, start page, icon) into the
# engine. Runs on every launch from this script so edits apply immediately.
function Set-HeliumOverlay {
  if (-not (Test-Path $OverlayDir)) { Stop-Helium "missing $OverlayDir" }
  foreach ($dir in 'defaults\pref', 'distribution', 'helium') {
    New-Item -ItemType Directory -Force -Path (Join-Path $InstallDir $dir) | Out-Null
  }
  Copy-Item -Force (Join-Path $OverlayDir 'helium.cfg') (Join-Path $InstallDir 'helium.cfg')
  Copy-Item -Force (Join-Path $OverlayDir 'defaults\pref\autoconfig.js') (Join-Path $InstallDir 'defaults\pref\autoconfig.js')
  Copy-Item -Force (Join-Path $OverlayDir 'distribution\policies.json') (Join-Path $InstallDir 'distribution\policies.json')
  Copy-Item -Force -Recurse (Join-Path $OverlayDir 'helium\*') (Join-Path $InstallDir 'helium')

  # Gecko looks up a window's icon as chrome\icons\default\<window id>.ico.
  if (Test-Path $IconFile) {
    $iconDirs = @(
      (Join-Path $InstallDir 'browser\chrome\icons\default'),
      (Join-Path $InstallDir 'chrome\icons\default')
    )
    foreach ($base in $iconDirs) {
      New-Item -ItemType Directory -Force -Path $base | Out-Null
      Copy-Item -Force $IconFile (Join-Path $base 'main-window.ico')
      Copy-Item -Force $IconFile (Join-Path $base 'default.ico')
    }
  }
}

function Get-ShortcutPaths {
  @(
    (Join-Path ([Environment]::GetFolderPath('Programs')) 'Helium.lnk'),
    (Join-Path ([Environment]::GetFolderPath('Desktop')) 'Helium.lnk')
  )
}

function Install-Shortcuts {
  if (-not (Test-Path $FirefoxExe)) { Install-Engine }
  Set-HeliumOverlay
  New-Item -ItemType Directory -Force -Path $ProfileDir | Out-Null
  $shell = New-Object -ComObject WScript.Shell
  foreach ($path in Get-ShortcutPaths) {
    # The shortcut starts the engine directly (no console window). The layer
    # is already applied; run helium.cmd again after editing .\runtime.
    $link = $shell.CreateShortcut($path)
    $link.TargetPath = $FirefoxExe
    $link.Arguments = "--profile `"$ProfileDir`""
    $link.WorkingDirectory = $InstallDir
    $link.IconLocation = "$IconFile,0"
    $link.Description = 'Helium - a private browser built on the Firefox engine'
    $link.Save()
    Write-Log "created $path"
  }
}

function Confirm-Action([string]$Question) {
  $reply = Read-Host "$Question [y/N]"
  return ($reply -match '^[yY]')
}

function Start-Helium([string[]]$FirefoxArgs) {
  if (-not (Test-Path $FirefoxExe)) { Install-Engine }
  Set-HeliumOverlay
  New-Item -ItemType Directory -Force -Path $ProfileDir | Out-Null
  # Invoking a GUI program with & returns immediately and quotes arguments
  # that contain spaces (e.g. a profile under "C:\Users\Jane Doe").
  & $FirefoxExe --profile $ProfileDir @FirefoxArgs
}

$passthrough = New-Object System.Collections.Generic.List[string]
foreach ($arg in $args) {
  switch -Exact ($arg) {
    { $_ -in '-h', '--help', '/?' } { Show-Usage; exit 0 }
    '--version' {
      Write-Output "Helium $HeliumVersion"
      if (Test-Path $FirefoxExe) { Write-Output ("Engine: Firefox " + (Get-Item $FirefoxExe).VersionInfo.ProductVersion) }
      exit 0
    }
    '--where' {
      Write-Output "data:    $HeliumHome"
      Write-Output "engine:  $InstallDir"
      Write-Output "profile: $ProfileDir"
      exit 0
    }
    '--setup' {
      if (Test-Path $FirefoxExe) { Set-HeliumOverlay; Write-Log 'already set up' } else { Install-Engine }
      exit 0
    }
    '--update' { Install-Engine; exit 0 }
    '--install-shortcut' { Install-Shortcuts; exit 0 }
    '--reset-profile' {
      if (-not (Confirm-Action "Delete $ProfileDir (bookmarks, history, saved logins)?")) { exit 1 }
      Remove-Item -Recurse -Force $ProfileDir -ErrorAction SilentlyContinue
      Write-Log 'profile reset'
      exit 0
    }
    '--uninstall' {
      if (-not (Confirm-Action "Remove $HeliumHome, including your Helium profile?")) { exit 1 }
      Remove-Item -Recurse -Force $HeliumHome -ErrorAction SilentlyContinue
      foreach ($path in Get-ShortcutPaths) { Remove-Item -Force $path -ErrorAction SilentlyContinue }
      Write-Log 'uninstalled'
      exit 0
    }
    '--private' { $passthrough.Add('--private-window') }
    default { $passthrough.Add($arg) }
  }
}

Start-Helium $passthrough.ToArray()
