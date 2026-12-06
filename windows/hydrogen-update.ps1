<#
  Hydrogen for Windows: installer and updater.

  Install (or repair), in PowerShell:
    irm https://github.com/balldob/hydrogen_browser/releases/latest/download/hydrogen-update.ps1 | iex

  That puts Hydrogen in %LOCALAPPDATA%\Programs\Hydrogen, adds Start menu and
  desktop shortcuts, and registers a "Hydrogen Update" scheduled task that runs
  this script when you sign in and every few hours. Each run checks the latest
  release on GitHub and, if it's newer and Hydrogen is closed, swaps it in.
  Your bookmarks, history and settings live in your profile
  (%APPDATA%\Hydrogen) and are kept.

  Options when run as a file:
    -Quiet      no console output (used by the scheduled task)
    -Uninstall  remove Hydrogen, its shortcuts and the scheduled task
                (your profile is left alone)
#>
[CmdletBinding()]
param(
  [switch]$Quiet,
  [switch]$Uninstall
)

& {
  $ErrorActionPreference = 'Stop'
  $ProgressPreference = 'SilentlyContinue'   # makes downloads much faster in Windows PowerShell
  [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12

  $Repo = 'balldob/hydrogen_browser'
  $Root = Join-Path $env:LOCALAPPDATA 'Programs\Hydrogen'
  $App = Join-Path $Root 'app'
  $Exe = Join-Path $App 'hydrogen.exe'
  $Stamp = Join-Path $Root 'release.txt'
  $Self = Join-Path $Root 'hydrogen-update.ps1'
  $LogFile = Join-Path $Root 'update.log'
  $TaskName = 'Hydrogen Update'
  $StartMenuLink = Join-Path ([Environment]::GetFolderPath('Programs')) 'Hydrogen.lnk'
  $DesktopLink = Join-Path ([Environment]::GetFolderPath('Desktop')) 'Hydrogen.lnk'
  $UninstallKey = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\Hydrogen'

  function Log([string]$Message) {
    if (Test-Path $Root) { Add-Content -Path $LogFile -Value "$(Get-Date -Format s) $Message" }
    if (-not $Quiet) { Write-Host "hydrogen: $Message" }
  }

  function Get-Arch {
    # Win32_Processor reports the real CPU even from an emulated x64 PowerShell.
    switch ((Get-CimInstance Win32_Processor | Select-Object -First 1).Architecture) {
      12 { 'arm64' }
      9 { 'x64' }
      default { throw "Hydrogen has no build for this processor ($env:PROCESSOR_ARCHITECTURE)" }
    }
  }

  function Get-Asset($Release, [string]$Name) {
    $asset = $Release.assets | Where-Object { $_.name -eq $Name } | Select-Object -First 1
    if (-not $asset) { throw "release $($Release.tag_name) has no $Name" }
    $asset
  }

  function Save-Asset($Asset, [string]$Path) {
    Invoke-WebRequest -Uri $Asset.browser_download_url -OutFile $Path -UseBasicParsing -Headers @{ 'User-Agent' = 'hydrogen-updater' }
  }

  function Test-Running {
    [bool](Get-Process hydrogen -ErrorAction SilentlyContinue | Where-Object { $_.Path -and $_.Path.StartsWith($App, [StringComparison]::OrdinalIgnoreCase) })
  }

  function Show-Toast([string]$Text) {
    if ($Quiet -eq $false) { return }   # interactive runs already print to the console
    try {
      [void][Windows.UI.Notifications.ToastNotificationManager, Windows.UI.Notifications, ContentType = WindowsRuntime]
      [void][Windows.Data.Xml.Dom.XmlDocument, Windows.Data.Xml.Dom, ContentType = WindowsRuntime]
      $xml = New-Object Windows.Data.Xml.Dom.XmlDocument
      $xml.LoadXml("<toast><visual><binding template='ToastGeneric'><text>Hydrogen</text><text>$([Security.SecurityElement]::Escape($Text))</text></binding></visual></toast>")
      $appId = '{1AC14E77-02E7-4E5D-B744-2EB1AE5198B7}\WindowsPowerShell\v1.0\powershell.exe'
      [Windows.UI.Notifications.ToastNotificationManager]::CreateToastNotifier($appId).Show([Windows.UI.Notifications.ToastNotification]::new($xml))
    } catch { }
  }

  function Install-Integration([string]$Version) {
    $shell = New-Object -ComObject WScript.Shell
    foreach ($link in $StartMenuLink, $DesktopLink) {
      $s = $shell.CreateShortcut($link)
      $s.TargetPath = $Exe
      $s.WorkingDirectory = $App
      $s.IconLocation = "$Exe,0"
      $s.Description = 'Hydrogen web browser'
      $s.Save()
    }

    $action = New-ScheduledTaskAction -Execute 'powershell.exe' -Argument "-NoProfile -NonInteractive -WindowStyle Hidden -ExecutionPolicy Bypass -File `"$Self`" -Quiet"
    $settings = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -StartWhenAvailable -RunOnlyIfNetworkAvailable -ExecutionTimeLimit (New-TimeSpan -Minutes 30)
    $every6h = New-ScheduledTaskTrigger -Once -At (Get-Date).Date.AddHours(12) -RepetitionInterval (New-TimeSpan -Hours 6)
    $description = 'Keeps Hydrogen up to date. Installed by hydrogen-update.ps1.'
    try {
      $atLogOn = New-ScheduledTaskTrigger -AtLogOn -User "$env:USERDOMAIN\$env:USERNAME"
      Register-ScheduledTask -TaskName $TaskName -Action $action -Trigger @($atLogOn, $every6h) -Settings $settings -Description $description -Force | Out-Null
    } catch {
      # Some machines don't let a normal user add a sign-in trigger; every 6 hours still works.
      Register-ScheduledTask -TaskName $TaskName -Action $action -Trigger $every6h -Settings $settings -Description $description -Force | Out-Null
    }

    New-Item -Path $UninstallKey -Force | Out-Null
    $values = @{
      DisplayName = 'Hydrogen'
      DisplayVersion = $Version
      Publisher = 'Hydrogen Project'
      DisplayIcon = "$Exe,0"
      InstallLocation = $Root
      URLInfoAbout = "https://github.com/$Repo"
      UninstallString = "powershell.exe -NoProfile -ExecutionPolicy Bypass -File `"$Self`" -Uninstall"
    }
    foreach ($k in $values.Keys) { Set-ItemProperty -Path $UninstallKey -Name $k -Value $values[$k] }
    Set-ItemProperty -Path $UninstallKey -Name NoModify -Value 1 -Type DWord
    Set-ItemProperty -Path $UninstallKey -Name NoRepair -Value 1 -Type DWord
  }

  function Uninstall-Hydrogen {
    if (Test-Running) { throw 'close Hydrogen first, then run this again' }
    Unregister-ScheduledTask -TaskName $TaskName -Confirm:$false -ErrorAction SilentlyContinue
    Remove-Item $StartMenuLink, $DesktopLink -Force -ErrorAction SilentlyContinue
    Remove-Item $UninstallKey -Recurse -Force -ErrorAction SilentlyContinue
    Remove-Item $Root -Recurse -Force
    Write-Host 'hydrogen: uninstalled. Your profile (bookmarks, settings) is still in %APPDATA%\Hydrogen.'
  }

  function Update-Hydrogen {
    $arch = Get-Arch
    $release = Invoke-RestMethod -Uri "https://api.github.com/repos/$Repo/releases/latest" -Headers @{ 'User-Agent' = 'hydrogen-updater'; Accept = 'application/vnd.github+json' }
    $tag = $release.tag_name
    $installed = if (Test-Path $Stamp) { (Get-Content $Stamp -Raw).Trim() } else { '' }
    $firstInstall = -not (Test-Path $Exe)

    if (-not $firstInstall -and $installed -eq $tag) {
      Log "up to date ($tag)"
      return
    }
    if (Test-Running) {
      Log "$tag is available; it will be installed the next time this runs while Hydrogen is closed"
      return
    }

    Log "downloading Hydrogen $tag for $arch..."
    New-Item -ItemType Directory -Force -Path $Root | Out-Null
    $work = Join-Path $env:TEMP "hydrogen-update-$([guid]::NewGuid().ToString('N'))"
    New-Item -ItemType Directory -Path $work | Out-Null
    try {
      $zipName = "hydrogen-windows-$arch.zip"
      $zip = Join-Path $work $zipName
      Save-Asset (Get-Asset $release $zipName) $zip
      Save-Asset (Get-Asset $release 'SHA256SUMS') (Join-Path $work 'SHA256SUMS')
      $expected = (Get-Content (Join-Path $work 'SHA256SUMS') | Where-Object { $_ -match "^([0-9a-f]{64})\s+\*?$([regex]::Escape($zipName))$" } | ForEach-Object { $Matches[1] }) | Select-Object -First 1
      $actual = (Get-FileHash $zip -Algorithm SHA256).Hash.ToLowerInvariant()
      if (-not $expected -or $actual -ne $expected) { throw "checksum mismatch for $zipName; not installing it" }

      Log 'unpacking...'
      Expand-Archive -Path $zip -DestinationPath (Join-Path $work 'x')
      $new = Join-Path $work 'x\hydrogen'
      if (-not (Test-Path (Join-Path $new 'hydrogen.exe'))) { throw 'the download has no hydrogen\hydrogen.exe' }

      # Swap the folders, putting the old one back if anything goes wrong.
      $old = "$App.old"
      if (Test-Path $old) { Remove-Item $old -Recurse -Force }
      if (Test-Path $App) { Rename-Item $App (Split-Path $old -Leaf) }
      try {
        Move-Item $new $App
      } catch {
        if (Test-Path $old) { Rename-Item $old (Split-Path $App -Leaf) }
        throw
      }
      if (Test-Path $old) { Remove-Item $old -Recurse -Force -ErrorAction SilentlyContinue }

      # Keep this script up to date too.
      Save-Asset (Get-Asset $release 'hydrogen-update.ps1') (Join-Path $work 'hydrogen-update.ps1')
      Copy-Item (Join-Path $work 'hydrogen-update.ps1') $Self -Force
      Set-Content -Path $Stamp -Value $tag

      Install-Integration $tag
    } finally {
      Remove-Item $work -Recurse -Force -ErrorAction SilentlyContinue
    }

    if ($firstInstall) {
      Log "installed Hydrogen $tag. Open it from the Start menu or the desktop shortcut; it will keep itself up to date."
    } else {
      Log "updated Hydrogen to $tag"
      Show-Toast "Updated to $tag. The new version opens next time you start Hydrogen."
    }
  }

  try {
    if ($Uninstall) { Uninstall-Hydrogen } else { Update-Hydrogen }
  } catch {
    Log "error: $($_.Exception.Message)"
    if (-not $Quiet) { Write-Host 'hydrogen: something went wrong; see the message above.' -ForegroundColor Red }
  }
}
