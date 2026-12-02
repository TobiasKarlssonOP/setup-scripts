# setup-scripts

Run `post-install.ps1` on Windows to install work apps, configure Firefox and the
taskbar, and remove selected bundled apps. Edit the configuration lists near the
top of the script before running it.

```powershell
Unblock-File .\post-install.ps1
Set-ExecutionPolicy RemoteSigned -Scope Process
.\post-install.ps1
```

Close Firefox first. The script requests administrator access automatically;
use the same Windows account you want to configure.

## Bundled app cleanup

`$bloatwarePackageNames` is an exact-name allowlist covering Microsoft casual
games, Candy Crush/Bubble Witch, LinkedIn, Xbox apps/Game Bar, Clipchamp,
News/Weather, Tips, Feedback Hub, and legacy 3D/Mixed Reality apps.

Matching apps and their app data are removed from the account running the
script. Their provisioning is also removed so new Windows accounts do not
receive them. Existing other accounts are not changed. Re-running skips apps
that are already absent; failures are reported in the summary and transcript.

Microsoft Store, Edge/WebView2, OneDrive, Photos, Calculator, Notepad, modern
Paint, and work apps are not targeted. Game Bar removal disables its recording
features. Only listed game packages are removed, not arbitrary installed games.
Store apps can generally be reinstalled through Microsoft Store; Windows or OEM
updates may reintroduce bundled apps. LinkedIn web shortcuts or other non-Appx
installations are not removed by this cleanup.