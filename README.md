# gaming_overlay_error

PowerShell script that removes the components that cause the **"Gaming overlay link missing"** pop-up on
Windows 11 IoT Enterprise.  It can safely be executed on kiosks and other locked-down images where the
optional Xbox Gaming Overlay application is not desired.

## What the script does

1. Optionally removes the `Microsoft.XboxGamingOverlay` application (if it is present).
2. Disables Game DVR capture functionality for the current user so Windows stops trying to launch the overlay.
3. Re-registers the `ms-gamebar` and `ms-gamebarservices` protocol handlers so the links are harmless.

All operations are idempotent and the script emits helpful progress messages so you can see exactly what was
changed.

## Usage

```powershell
PS C:\> Set-ExecutionPolicy -ExecutionPolicy RemoteSigned -Scope Process
PS C:\> .\Remove-GamingOverlayError.ps1
```

Run the script from an elevated PowerShell session.  You can tailor it with the following optional switches:

- `-SkipAppRemoval` – do not uninstall the Xbox Gaming Overlay app, only apply the registry fixes.
- `-SkipRegistryUpdates` – leave the registry untouched if you only want to remove the application.

The script supports `-WhatIf` and `-Verbose` thanks to `SupportsShouldProcess` in the parameter block.
