# Run with:
#   Set-ExecutionPolicy RemoteSigned -Scope Process
#   .\install-programs.ps1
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
    @{ Name = "Slack";                    Id = "SlackTechnologies.Slack" },
    @{ Name = "Microsoft Teams";          Id = "Microsoft.Teams" },
    @{ Name = "Microsoft Office";         Id = "Microsoft.Office"; Interactive = $true }
)

# --- Firefox extensions ---
# Installed silently via Firefox enterprise policy (policies.json) on next Firefox start.
# Id = the add-on's extension ID (shown on about:support / about:debugging after a manual install).
$firefoxExtensions = @(
    @{ Name = "FoxyProxy Standard";               Id = "foxyproxy@eric.h.jung";   Url = "https://addons.mozilla.org/firefox/downloads/latest/foxyproxy-standard/latest.xpi" },
    @{ Name = "Firefox Multi-Account Containers"; Id = "@testpilot-containers";   Url = "https://addons.mozilla.org/firefox/downloads/latest/multi-account-containers/latest.xpi" }
)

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
            }
        }
        $policies = [ordered]@{ policies = [ordered]@{ ExtensionSettings = $extensionSettings } }

        # Write UTF-8 without BOM (Firefox's policy parser does not accept a BOM)
        $json = $policies | ConvertTo-Json -Depth 10
        [System.IO.File]::WriteAllText($policiesPath, $json, [System.Text.UTF8Encoding]::new($false))

        foreach ($ext in $firefoxExtensions) {
            Write-Host "  $($ext.Name) will be installed on next Firefox start." -ForegroundColor Green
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

if ($failedPackages.Count -eq 0 -and $failedExtensions.Count -eq 0) {
    Write-Host ""
    Write-Host "All items installed successfully." -ForegroundColor Green
}

Write-Host ""
Write-Host "Manual step - FoxyProxy -> Burp Suite proxy:" -ForegroundColor Yellow
Write-Host "  Open FoxyProxy options > Proxies > Add: Type HTTP, Hostname 127.0.0.1, Port 8080, Title 'Burp Suite'." -ForegroundColor Yellow
Write-Host ""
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
