# Run with:
#   Unblock-File .\post-install.ps1
#   Set-ExecutionPolicy RemoteSigned -Scope Process
#   .\post-install.ps1
#
# Works in both Windows PowerShell 5.1 and PowerShell 7 (pwsh).

# ============================================================
#  Self-elevate when not running as Administrator
# ============================================================
$isAdmin = ([Security.Principal.WindowsPrincipal] [Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole(
    [Security.Principal.WindowsBuiltInRole]::Administrator
)

if (-not $isAdmin) {
    $scriptPath = if ($PSCommandPath) { $PSCommandPath } else { $MyInvocation.MyCommand.Path }
    if (-not $scriptPath) {
        throw "Unable to determine script path for elevation."
    }

    # Relaunch with the same PowerShell host (powershell.exe or pwsh.exe)
    $hostExe = (Get-Process -Id $PID).Path
    Start-Process -FilePath $hostExe -ArgumentList @(
        "-NoProfile",
        "-ExecutionPolicy", "Bypass",
        "-File", "`"$scriptPath`""
    ) -Verb RunAs
    exit
}

# ============================================================
#  Configuration - edit the lists below to add/remove items
# ============================================================

# --- Winget packages ---
# Format: @{ Name = "Display Name"; Id = "Winget.PackageId"; Interactive = $true (optional) }
# Find IDs with: winget search <name>
$wingetPackages = @(
    @{ Name = "PowerShell 7 (pwsh)";      Id = "Microsoft.PowerShell" },
    @{ Name = "Git";                      Id = "Git.Git" },
    @{ Name = "Visual Studio Code";       Id = "Microsoft.VisualStudioCode" },
    @{ Name = "Node.js LTS (incl. npm)";  Id = "OpenJS.NodeJS.LTS" },
    @{ Name = "1Password";                Id = "AgileBits.1Password" },
    @{ Name = "Burp Suite Professional";  Id = "PortSwigger.BurpSuite.Professional" },
    @{ Name = "Mozilla Firefox";          Id = "Mozilla.Firefox" },
    @{ Name = "JetBrains Toolbox";        Id = "JetBrains.Toolbox" },
    # Toolbox has no CLI for installing IDEs, so IntelliJ is installed directly.
    # Since 2025.3 IntelliJ IDEA is a single unified product (Ultimate with subscription).
    @{ Name = "IntelliJ IDEA";            Id = "JetBrains.IntelliJIDEA" },
    @{ Name = "Slack";                    Id = "SlackTechnologies.Slack" },
    @{ Name = "Microsoft Teams";          Id = "Microsoft.Teams" },
    # Office must not be Interactive: winget only passes "/configure <xml>" to the
    # Office Deployment Tool in silent mode; without it setup.exe exits with -1.
    @{ Name = "Microsoft Office";         Id = "Microsoft.Office" }
)

# --- Bundled apps to uninstall ---
# Exact package names only: do not use broad wildcards that could match Windows components.
# Removes apps (and their app data) from this account and provisioning for future accounts.
# Existing accounts are not changed. Game Bar removal also removes its recording features.
$bloatwarePackageNames = @(
    "Microsoft.MicrosoftSolitaireCollection",
    "Microsoft.MicrosoftMahjong",
    "Microsoft.MicrosoftJigsaw",
    "Microsoft.MicrosoftSudoku",
    "Microsoft.MicrosoftMinesweeper",
    "Microsoft.MicrosoftTreasureHunt",
    "king.com.CandyCrushSaga",
    "king.com.CandyCrushSodaSaga",
    "king.com.CandyCrushFriends",
    "king.com.BubbleWitch3Saga",
    "7EE7776C.LinkedInforWindows",
    "Microsoft.XboxApp",
    "Microsoft.GamingApp",
    "Microsoft.XboxGamingOverlay",
    "Microsoft.XboxGameOverlay",
    "Microsoft.Xbox.TCUI",
    "Microsoft.XboxIdentityProvider",
    "Microsoft.XboxSpeechToTextOverlay",
    "Clipchamp.Clipchamp",
    "Microsoft.BingNews",
    "Microsoft.BingWeather",
    "Microsoft.Getstarted",
    "Microsoft.WindowsFeedbackHub",
    "Microsoft.Microsoft3DViewer",
    "Microsoft.MSPaint", # Legacy Paint 3D; modern Paint is Microsoft.Paint.
    "Microsoft.MixedReality.Portal"
)

# --- Firefox extensions ---
# Installed silently via Firefox enterprise policy (policies.json) on next Firefox start.
# Id = the add-on's extension ID (shown on about:support / about:debugging after a manual install).
$firefoxExtensions = @(
    @{ Name = "FoxyProxy Standard";               Id = "foxyproxy@eric.h.jung";   Url = "https://addons.mozilla.org/firefox/downloads/latest/foxyproxy-standard/latest.xpi" },
    @{ Name = "Firefox Multi-Account Containers"; Id = "@testpilot-containers";   Url = "https://addons.mozilla.org/firefox/downloads/latest/multi-account-containers/latest.xpi" },
    @{ Name = "1Password";                        Id = "{d634138d-c276-4fc8-924b-40a0ea21d284}"; Url = "https://addons.mozilla.org/firefox/downloads/latest/1password-x-password-manager/latest.xpi" }
)

# --- FoxyProxy configuration (managed via policy; options page becomes read-only) ---
# Proxies can still be switched from the toolbar popup. mode: "disable", "pattern" or "<hostname>:<port>".
$foxyProxyConfig = [ordered]@{
    mode = "disable"
    data = @(
        [ordered]@{
            active   = $true
            title    = "Burp Suite"
            type     = "http"
            hostname = "127.0.0.1"
            port     = "8080"
            proxyDNS = $true
            color    = "#ff6633"
        }
    )
}

# --- Firefox containers ---
# icon:  fingerprint, briefcase, dollar, cart, vacation, gift, food, fruit, pet, tree, chill, circle, fence
# color: blue, cyan, green, yellow, orange, red, pink, purple, gray
$firefoxContainers = @(
    [ordered]@{ name = "OP";  icon = "briefcase"; color = "cyan" },
    [ordered]@{ name = "One"; icon = "circle";    color = "green" },
    [ordered]@{ name = "Two"; icon = "tree";      color = "orange" }
)

# --- Firefox bookmarks toolbar (shown always) ---
$firefoxBookmarks = @(
    [ordered]@{ Title = "Outlook";                      URL = "https://outlook.office.com/mail/" },
    [ordered]@{ Title = "Burp Suite - Account/Licence"; URL = "https://portswigger.net/users" }
)

# --- Taskbar (Windows 11 Pro/Enterprise) ---
# Only these apps are pinned (left to right); default pins (Edge, Store, Explorer) are removed.
# Shortcut = Start Menu .lnk file name (wildcards allowed), searched in the user and all-users Start Menu.
# If no .lnk exists (MSIX apps), the name without ".lnk" is matched against Start's app list instead.
$taskbarPins = @(
    @{ Name = "Firefox";            Shortcut = "Firefox.lnk" },
    @{ Name = "Visual Studio Code"; Shortcut = "Visual Studio Code.lnk" },
    @{ Name = "1Password";          Shortcut = "1Password.lnk" },
    @{ Name = "Burp Suite";         Shortcut = "Burp Suite Professional*.lnk" }
)
$hideTaskbarSearch  = $true
$hideTaskbarWidgets = $true
$hideTaskbarTaskView = $true

# ============================================================
#  Winget exit codes
# ============================================================
$WINGET_UPDATE_NOT_APPLICABLE      = -1978335189  # 0x8A15002B - already installed, no newer version
$WINGET_PACKAGE_ALREADY_INSTALLED  = -1978335135  # 0x8A150061
$WINGET_REBOOT_REQUIRED_TO_FINISH  = -1978334967  # 0x8A150109
$WINGET_REBOOT_REQUIRED_TO_INSTALL = -1978334966  # 0x8A15010A
$MSI_REBOOT_REQUIRED               = 3010
$MSI_REBOOT_INITIATED              = 1641

# ============================================================
#  State
# ============================================================
$installedPackages = [System.Collections.Generic.List[string]]::new()
$skippedPackages   = [System.Collections.Generic.List[string]]::new()
$failedPackages    = [System.Collections.Generic.List[string]]::new()
$failedExtensions  = [System.Collections.Generic.List[string]]::new()
$failedSettings    = [System.Collections.Generic.List[string]]::new()
$removedApps       = [System.Collections.Generic.List[string]]::new()
$deprovisionedApps = [System.Collections.Generic.List[string]]::new()
$failedAppRemovals = [System.Collections.Generic.List[string]]::new()
$rebootRequired    = $false

$logFile = Join-Path $env:TEMP ("install-programs_{0:yyyyMMdd_HHmmss}.log" -f (Get-Date))
Start-Transcript -Path $logFile | Out-Null

function Write-Section([string]$Title) {
    Write-Host ""
    Write-Host "=== $Title ===" -ForegroundColor Magenta
}

function Test-WingetPackageInstalled([string]$Id) {
    winget list --id $Id --exact --accept-source-agreements --disable-interactivity *> $null
    return $LASTEXITCODE -eq 0
}

# ============================================================
#  Pre-flight checks
# ============================================================
if (-not (Get-Command winget -ErrorAction SilentlyContinue)) {
    Write-Host "winget was not found. Install/update 'App Installer' from the Microsoft Store and re-run this script." -ForegroundColor Red
    Stop-Transcript | Out-Null
    Read-Host "Press Enter to exit"
    exit 1
}

Write-Section "Updating winget sources"
winget source update --disable-interactivity | Out-Null

# ============================================================
#  Remove selected bundled apps
# ============================================================
Write-Section "Removing bundled apps"
try {
    $bundledApps = @(Get-AppxPackage -ErrorAction Stop |
        Where-Object { $_.Name -in $bloatwarePackageNames })
    foreach ($app in $bundledApps) {
        try {
            Remove-AppxPackage -Package $app.PackageFullName -ErrorAction Stop
            $removedApps.Add($app.Name)
            Write-Host "  Removed $($app.Name) from this account." -ForegroundColor Green
        }
        catch {
            Write-Warning "Failed to remove $($app.Name) from this account: $_"
            $failedAppRemovals.Add("Current account: $($app.Name)")
        }
    }
}
catch {
    Write-Warning "Failed to list installed bundled apps: $_"
    $failedAppRemovals.Add("Installed app inventory")
}

try {
    $provisionedApps = @(Get-AppxProvisionedPackage -Online -ErrorAction Stop |
        Where-Object { $_.DisplayName -in $bloatwarePackageNames })
    foreach ($app in $provisionedApps) {
        try {
            Remove-AppxProvisionedPackage -Online -PackageName $app.PackageName -ErrorAction Stop | Out-Null
            $deprovisionedApps.Add($app.DisplayName)
            Write-Host "  Removed $($app.DisplayName) provisioning for future accounts." -ForegroundColor Green
        }
        catch {
            Write-Warning "Failed to remove provisioning for $($app.DisplayName): $_"
            $failedAppRemovals.Add("Future accounts: $($app.DisplayName)")
        }
    }
}
catch {
    Write-Warning "Failed to list provisioned bundled apps: $_"
    $failedAppRemovals.Add("Provisioned app inventory")
}

# ============================================================
#  Install winget packages (sequential)
# ============================================================
Write-Section "Installing programs"
$i = 0
foreach ($pkg in $wingetPackages) {
    $i++
    $prefix = "[$i/$($wingetPackages.Count)]"

    if (Test-WingetPackageInstalled $pkg.Id) {
        Write-Host "$prefix $($pkg.Name) is already installed, skipping." -ForegroundColor DarkGray
        $skippedPackages.Add($pkg.Name)
        continue
    }

    Write-Host "$prefix Installing $($pkg.Name)..." -ForegroundColor Cyan

    $wingetArgs = @(
        "install", "--id", $pkg.Id, "--exact",
        "--source", "winget",
        "--accept-package-agreements", "--accept-source-agreements"
    )
    if ($pkg.Interactive) { $wingetArgs += "--interactive" } else { $wingetArgs += "--silent" }

    $output = & winget @wingetArgs 2>&1
    $exitCode = $LASTEXITCODE

    switch ($exitCode) {
        0 {
            Write-Host "  $($pkg.Name) installed successfully." -ForegroundColor Green
            $installedPackages.Add($pkg.Name)
        }
        { $_ -in $MSI_REBOOT_REQUIRED, $MSI_REBOOT_INITIATED, $WINGET_REBOOT_REQUIRED_TO_FINISH, $WINGET_REBOOT_REQUIRED_TO_INSTALL } {
            Write-Host "  $($pkg.Name) installed (reboot required)." -ForegroundColor Yellow
            $installedPackages.Add($pkg.Name)
            $rebootRequired = $true
        }
        { $_ -in $WINGET_UPDATE_NOT_APPLICABLE, $WINGET_PACKAGE_ALREADY_INSTALLED } {
            Write-Host "  $($pkg.Name) is already installed, skipping." -ForegroundColor DarkGray
            $skippedPackages.Add($pkg.Name)
        }
        default {
            Write-Warning ("Failed to install {0} (exit code {1} / 0x{2:X8})" -f $pkg.Name, $exitCode, $exitCode)
            $output | Select-Object -Last 10 | ForEach-Object { Write-Host "    $_" -ForegroundColor DarkRed }
            $failedPackages.Add($pkg.Name)
        }
    }
}

# Refresh PATH so newly installed tools (git, node, npm, code, pwsh) are usable in this session
$env:Path = [Environment]::GetEnvironmentVariable("Path", "Machine") + ";" +
            [Environment]::GetEnvironmentVariable("Path", "User")

# ============================================================
#  Firefox extensions via enterprise policy
#  Writes <Firefox install dir>\distribution\policies.json.
#  Firefox installs the extensions silently on next start - no
#  prompts, and Firefox is not launched as Administrator.
# ============================================================
Write-Section "Configuring Firefox extensions"
$firefoxDir = @(
    "${env:ProgramFiles}\Mozilla Firefox",
    "${env:ProgramFiles(x86)}\Mozilla Firefox"
) | Where-Object { Test-Path (Join-Path $_ "firefox.exe") } | Select-Object -First 1

if ($firefoxDir) {
    $distributionDir = Join-Path $firefoxDir "distribution"
    $policiesPath    = Join-Path $distributionDir "policies.json"

    try {
        New-Item -ItemType Directory -Path $distributionDir -Force | Out-Null

        if (Test-Path $policiesPath) {
            $backupPath = "$policiesPath.{0:yyyyMMdd_HHmmss}.bak" -f (Get-Date)
            Copy-Item $policiesPath $backupPath -Force
            Write-Host "Existing policies.json backed up to $backupPath" -ForegroundColor DarkGray
        }

        $extensionSettings = [ordered]@{}
        foreach ($ext in $firefoxExtensions) {
            $extensionSettings[$ext.Id] = [ordered]@{
                installation_mode = "normal_installed"
                install_url       = $ext.Url
                # Pin the button to the toolbar on install (existing installs are handled below)
                default_area      = "navbar"
            }
        }
        $policies = [ordered]@{
            policies = [ordered]@{
                ExtensionSettings = $extensionSettings
                "3rdparty"        = [ordered]@{
                    Extensions = [ordered]@{ "foxyproxy@eric.h.jung" = $foxyProxyConfig }
                }
                Containers        = [ordered]@{ Default = $firefoxContainers }
                DisplayBookmarksToolbar = "always"
                Bookmarks         = @($firefoxBookmarks | ForEach-Object {
                    [ordered]@{ Title = $_.Title; URL = $_.URL; Placement = "toolbar" }
                })
            }
        }

        # Write UTF-8 without BOM (Firefox's policy parser does not accept a BOM)
        $json = $policies | ConvertTo-Json -Depth 10
        [System.IO.File]::WriteAllText($policiesPath, $json, [System.Text.UTF8Encoding]::new($false))

        foreach ($ext in $firefoxExtensions) {
            Write-Host "  $($ext.Name) will be installed on next Firefox start." -ForegroundColor Green
        }
        Write-Host "  FoxyProxy 'Burp Suite' proxy configured." -ForegroundColor Green
        Write-Host "  Bookmarks toolbar: $(($firefoxBookmarks | ForEach-Object { $_.Title }) -join ', ')" -ForegroundColor Green

        # The Containers policy only seeds profiles without a containers.json, so existing
        # profiles get their containers.json reset (backed up). A marker file records the
        # applied container set so re-runs don't reset again.
        $containerSignature = ($firefoxContainers | ForEach-Object { "$($_.name)/$($_.icon)/$($_.color)" }) -join "|"
        $profilesDir = Join-Path $env:APPDATA "Mozilla\Firefox\Profiles"
        $staleFiles = @(Get-ChildItem -Path $profilesDir -Filter "containers.json" -Recurse -Depth 1 -ErrorAction SilentlyContinue |
            Where-Object {
                $marker = Join-Path $_.DirectoryName "post-install-containers.txt"
                -not ((Test-Path $marker) -and (Get-Content $marker -Raw).Trim() -eq $containerSignature)
            })

        if ($staleFiles.Count -gt 0 -and (Get-Process -Name firefox -ErrorAction SilentlyContinue)) {
            Write-Warning "Firefox is running - containers in existing profiles were not updated. Close Firefox and re-run the script."
            $failedExtensions.Add("Firefox containers (Firefox was running)")
        }
        else {
            foreach ($file in $staleFiles) {
                $backupPath = "$($file.FullName).$(Get-Date -Format 'yyyyMMdd_HHmmss').bak"
                Move-Item $file.FullName $backupPath -Force
                Set-Content -Path (Join-Path $file.DirectoryName "post-install-containers.txt") -Value $containerSignature
                Write-Host "  Reset containers in profile $($file.Directory.Name) (backup: $backupPath)" -ForegroundColor DarkGray
            }
            Write-Host "  Containers configured: $(($firefoxContainers | ForEach-Object { $_.name }) -join ', ')" -ForegroundColor Green
        }

        # default_area only pins add-ons when they are first installed, so add-ons already
        # installed in existing profiles are pinned by editing the saved toolbar layout
        # (browser.uiCustomization.state in prefs.js). Firefox rewrites prefs.js on exit,
        # so this requires Firefox to be closed.
        # Button widget ID = extension ID lowercased, other chars -> "_", + "-browser-action".
        $pinWidgetIds = @($firefoxExtensions | ForEach-Object { ($_.Id.ToLower() -replace '[^a-z0-9_-]', '_') + '-browser-action' })
        $prefsFiles = @(Get-ChildItem -Path $profilesDir -Filter "prefs.js" -Recurse -Depth 1 -ErrorAction SilentlyContinue)
        $uiStatePattern = 'user_pref\("browser\.uiCustomization\.state",\s*"((?:[^"\\]|\\.)*)"\);'

        if ($prefsFiles.Count -gt 0 -and (Get-Process -Name firefox -ErrorAction SilentlyContinue)) {
            Write-Warning "Firefox is running - add-on buttons in existing profiles were not pinned. Close Firefox and re-run the script."
            $failedExtensions.Add("Firefox toolbar pins (Firefox was running)")
        }
        else {
            foreach ($prefsFile in $prefsFiles) {
                try {
                    $prefs = [System.IO.File]::ReadAllText($prefsFile.FullName)
                    $match = [regex]::Match($prefs, $uiStatePattern)
                    # No saved layout = Firefox defaults, where default_area applies on install
                    if (-not $match.Success) { continue }

                    $stateJson = [regex]::Replace($match.Groups[1].Value, '\\(.)', {
                        param($m) if ($m.Groups[1].Value -eq 'n') { "`n" } else { $m.Groups[1].Value }
                    })
                    $state = $stateJson | ConvertFrom-Json
                    if (-not $state.placements -or $null -eq $state.placements.'nav-bar') { continue }

                    $missing = @($pinWidgetIds | Where-Object { @($state.placements.'nav-bar') -notcontains $_ })
                    if ($missing.Count -eq 0) { continue }

                    # Move the buttons out of the extensions menu (or any other area) into the
                    # toolbar, just before the puzzle-piece extensions button
                    foreach ($area in @($state.placements.PSObject.Properties)) {
                        $area.Value = @($area.Value | Where-Object { $missing -notcontains $_ })
                    }
                    $navBar = [System.Collections.Generic.List[object]]::new()
                    foreach ($item in $state.placements.'nav-bar') { $navBar.Add($item) }
                    $insertAt = $navBar.IndexOf('unified-extensions-button')
                    if ($insertAt -lt 0) { $insertAt = $navBar.Count }
                    $navBar.InsertRange($insertAt, [object[]]$missing)
                    $state.placements.'nav-bar' = $navBar.ToArray()

                    $escaped = ($state | ConvertTo-Json -Depth 10 -Compress).Replace('\', '\\').Replace('"', '\"')
                    $newPref = 'user_pref("browser.uiCustomization.state", "' + $escaped + '");'
                    $backupPath = "$($prefsFile.FullName).$(Get-Date -Format 'yyyyMMdd_HHmmss').bak"
                    Copy-Item $prefsFile.FullName $backupPath -Force
                    $prefs = $prefs.Substring(0, $match.Index) + $newPref + $prefs.Substring($match.Index + $match.Length)
                    [System.IO.File]::WriteAllText($prefsFile.FullName, $prefs, [System.Text.UTF8Encoding]::new($false))
                    Write-Host "  Pinned add-on buttons in profile $($prefsFile.Directory.Name) (backup: $backupPath)" -ForegroundColor DarkGray
                }
                catch {
                    Write-Warning "Failed to pin add-on buttons in profile $($prefsFile.Directory.Name): $_"
                    $failedExtensions.Add("Firefox toolbar pins ($($prefsFile.Directory.Name))")
                }
            }
            Write-Host "  Add-on buttons pinned to the toolbar." -ForegroundColor Green
        }
    }
    catch {
        Write-Warning "Failed to write Firefox policies.json: $_"
        foreach ($ext in $firefoxExtensions) { $failedExtensions.Add($ext.Name) }
    }
}
else {
    Write-Warning "Firefox installation not found - skipping extension installation."
    foreach ($ext in $firefoxExtensions) { $failedExtensions.Add($ext.Name) }
}

# ============================================================
#  Configure taskbar
# ============================================================
Write-Section "Configuring taskbar"

function Set-RegistryDword([string]$Path, [string]$Name, [int]$Value) {
    if (-not (Test-Path $Path)) { New-Item -Path $Path -Force | Out-Null }
    Set-ItemProperty -Path $Path -Name $Name -Value $Value -Type DWord -Force
}

try {
    if ($hideTaskbarSearch) {
        Set-RegistryDword "HKCU:\Software\Microsoft\Windows\CurrentVersion\Search" "SearchboxTaskbarMode" 0
        Write-Host "  Search box hidden." -ForegroundColor Green
    }
}
catch {
    Write-Warning "Failed to hide taskbar search: $_"
    $failedSettings.Add("Hide taskbar search")
}

try {
    if ($hideTaskbarWidgets) {
        # Policy instead of the TaskbarDa user setting, which Windows blocks scripts from changing
        Set-RegistryDword "HKLM:\SOFTWARE\Policies\Microsoft\Dsh" "AllowNewsAndInterests" 0
        Write-Host "  Widgets disabled." -ForegroundColor Green
    }
}
catch {
    Write-Warning "Failed to disable widgets: $_"
    $failedSettings.Add("Hide taskbar widgets")
}

try {
    if ($hideTaskbarTaskView) {
        Set-RegistryDword "HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced" "ShowTaskViewButton" 0
        # The user setting alone is not always honoured, so also set the machine policy
        Set-RegistryDword "HKLM:\SOFTWARE\Policies\Microsoft\Windows\Explorer" "HideTaskViewButton" 1
        Write-Host "  Task View button hidden." -ForegroundColor Green
    }
}
catch {
    Write-Warning "Failed to hide Task View button: $_"
    $failedSettings.Add("Hide Task View button")
}

try {
    $startMenuDirs = @(
        (Join-Path $env:APPDATA "Microsoft\Windows\Start Menu\Programs"),
        (Join-Path $env:ProgramData "Microsoft\Windows\Start Menu\Programs")
    )
    # Everything shown in Start's "All apps" list (Name + AUMID in Path), incl. MSIX apps
    $appsFolder = @((New-Object -ComObject Shell.Application).NameSpace('shell:AppsFolder').Items() |
        ForEach-Object { [pscustomobject]@{ Name = $_.Name; Path = $_.Path } })
    $pinXml = [System.Collections.Generic.List[string]]::new()
    foreach ($pin in $taskbarPins) {
        $lnk = Get-ChildItem -Path $startMenuDirs -Filter $pin.Shortcut -Recurse -ErrorAction SilentlyContinue |
            Select-Object -First 1
        if ($lnk) {
            $linkPath = $lnk.FullName.Replace($env:APPDATA, "%APPDATA%").Replace($env:ProgramData, "%ALLUSERSPROFILE%")
            $pinXml.Add("        <taskbar:DesktopApp DesktopApplicationLinkPath=`"$([System.Security.SecurityElement]::Escape($linkPath))`" />")
            Write-Host "  Pinning $($pin.Name)" -ForegroundColor Green
            continue
        }
        # No .lnk (e.g. MSIX apps like 1Password) - pin by App User Model ID from the Apps folder.
        # Shell.Application is used instead of Get-StartApps, which is unreliable in pwsh 7.
        $appName = $pin.Shortcut -replace '\.lnk$', ''
        $startApp = $appsFolder | Where-Object { $_.Name -like $appName } | Select-Object -First 1
        if ($startApp) {
            $aumid = [System.Security.SecurityElement]::Escape($startApp.Path)
            # Packaged apps (AUMID "PackageFamilyName!AppId") need a UWA element
            if ($startApp.Path -match '^[^\\]+_[a-z0-9]{13}!') {
                $pinXml.Add("        <taskbar:UWA AppUserModelID=`"$aumid`" />")
            } else {
                $pinXml.Add("        <taskbar:DesktopApp DesktopApplicationID=`"$aumid`" />")
            }
            Write-Host "  Pinning $($pin.Name) ($($startApp.Path))" -ForegroundColor Green
            continue
        }
        $similar = $appsFolder | Where-Object { $_.Name -like "*$($pin.Name.Split(' ')[0])*" } |
            ForEach-Object { "$($_.Name) [$($_.Path)]" }
        Write-Warning "Start Menu entry for $($pin.Name) not found - not pinned."
        if ($similar) { Write-Host "    Similar entries: $($similar -join '; ')" -ForegroundColor DarkGray }
        $failedSettings.Add("Taskbar pin: $($pin.Name)")
    }

    $layoutXml = @"
<?xml version="1.0" encoding="utf-8"?>
<LayoutModificationTemplate
    xmlns="http://schemas.microsoft.com/Start/2014/LayoutModification"
    xmlns:defaultlayout="http://schemas.microsoft.com/Start/2014/FullDefaultLayout"
    xmlns:start="http://schemas.microsoft.com/Start/2014/StartLayout"
    xmlns:taskbar="http://schemas.microsoft.com/Start/2014/TaskbarLayout"
    Version="1">
  <CustomTaskbarLayoutCollection PinListPlacement="Replace">
    <defaultlayout:TaskbarLayout>
      <taskbar:TaskbarPinList>
$($pinXml -join "`r`n")
      </taskbar:TaskbarPinList>
    </defaultlayout:TaskbarLayout>
  </CustomTaskbarLayoutCollection>
</LayoutModificationTemplate>
"@
    $layoutDir  = Join-Path $env:ProgramData "post-install"
    $layoutPath = Join-Path $layoutDir "TaskbarLayout.xml"
    New-Item -ItemType Directory -Path $layoutDir -Force | Out-Null
    [System.IO.File]::WriteAllText($layoutPath, $layoutXml, [System.Text.UTF8Encoding]::new($false))

    # Same registry values as the "Start Layout" group policy
    $explorerPolicy = "HKLM:\SOFTWARE\Policies\Microsoft\Windows\Explorer"
    if (-not (Test-Path $explorerPolicy)) { New-Item -Path $explorerPolicy -Force | Out-Null }
    Set-ItemProperty -Path $explorerPolicy -Name "StartLayoutFile" -Value $layoutPath -Type ExpandString -Force
    Set-RegistryDword $explorerPolicy "LockedStartLayout" 1
    Write-Host "  Taskbar layout written to $layoutPath" -ForegroundColor Green
}
catch {
    Write-Warning "Failed to configure taskbar pins: $_"
    $failedSettings.Add("Taskbar pins")
}

# Restart Explorer so the taskbar picks up the changes (Windows relaunches it automatically)
Stop-Process -Name explorer -Force -ErrorAction SilentlyContinue

# ============================================================
#  Summary
# ============================================================
Write-Host ""
Write-Host "=============================" -ForegroundColor Green
Write-Host " Installation complete" -ForegroundColor Green
Write-Host "=============================" -ForegroundColor Green

if ($installedPackages.Count -gt 0) {
    Write-Host ""
    Write-Host "Installed:" -ForegroundColor Green
    $installedPackages | ForEach-Object { Write-Host "  + $_" -ForegroundColor Green }
}

if ($skippedPackages.Count -gt 0) {
    Write-Host ""
    Write-Host "Already installed:" -ForegroundColor DarkGray
    $skippedPackages | ForEach-Object { Write-Host "  = $_" -ForegroundColor DarkGray }
}

if ($failedPackages.Count -gt 0) {
    Write-Host ""
    Write-Warning "The following packages failed to install:"
    $failedPackages | ForEach-Object { Write-Host "  - $_" -ForegroundColor Red }
}

if ($failedExtensions.Count -gt 0) {
    Write-Host ""
    Write-Warning "The following Firefox extensions could not be configured:"
    $failedExtensions | ForEach-Object { Write-Host "  - $_" -ForegroundColor Red }
}

if ($failedSettings.Count -gt 0) {
    Write-Host ""
    Write-Warning "The following taskbar settings could not be applied:"
    $failedSettings | ForEach-Object { Write-Host "  - $_" -ForegroundColor Red }
}

if ($removedApps.Count -gt 0) {
    Write-Host ""
    Write-Host "Bundled apps removed from this account:" -ForegroundColor Green
    $removedApps | ForEach-Object { Write-Host "  - $_" -ForegroundColor Green }
}

if ($deprovisionedApps.Count -gt 0) {
    Write-Host ""
    Write-Host "Bundled app provisioning removed for future accounts:" -ForegroundColor Green
    $deprovisionedApps | ForEach-Object { Write-Host "  - $_" -ForegroundColor Green }
}

if ($failedAppRemovals.Count -gt 0) {
    Write-Host ""
    Write-Warning "The following bundled apps could not be removed:"
    $failedAppRemovals | ForEach-Object { Write-Host "  - $_" -ForegroundColor Red }
}

if ($failedPackages.Count -eq 0 -and $failedExtensions.Count -eq 0 -and $failedSettings.Count -eq 0 -and $failedAppRemovals.Count -eq 0) {
    Write-Host ""
    Write-Host "All setup steps completed successfully." -ForegroundColor Green
}

Write-Host ""
Write-Host "Restart Firefox to apply extensions, FoxyProxy settings and containers." -ForegroundColor Yellow
Write-Host "If the taskbar pins don't show yet, sign out and back in." -ForegroundColor Yellow
Write-Host "Open a new terminal to use git, node, npm, code and pwsh." -ForegroundColor Yellow
Write-Host "Log file: $logFile" -ForegroundColor DarkGray

Stop-Transcript | Out-Null

# ============================================================
#  Reboot handling
# ============================================================
if ($rebootRequired) {
    Write-Host ""
    Write-Host "One or more programs require a reboot to complete installation." -ForegroundColor Yellow
    $answer = Read-Host "Reboot now? [Y/N]"
    if ($answer -match '^[Yy]') {
        Restart-Computer -Force
    }
    else {
        Write-Host "Reboot skipped. Please reboot manually before using the installed programs." -ForegroundColor Yellow
    }
}

# Keep the elevated window open so the summary can be read
Read-Host "Press Enter to exit"
