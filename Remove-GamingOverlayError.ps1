<#
.SYNOPSIS
Disables the Windows 11 IoT gaming overlay components that trigger "Gaming overlay link missing" errors.

.DESCRIPTION
The script removes the optional Xbox Gaming Overlay UWP application (if present) and updates the Game DVR
and Game Bar protocol handler registry values so that the operating system no longer attempts to launch the
missing overlay.  It is idempotent and can safely be executed multiple times.

.PARAMETER SkipAppRemoval
Skips the removal of the Microsoft.XboxGamingOverlay application.

.PARAMETER SkipRegistryUpdates
Skips the registry updates that disable Game DVR and the Game Bar protocol handlers.

.EXAMPLE
PS> .\Remove-GamingOverlayError.ps1

Runs the full remediation: removes the Xbox Gaming Overlay application and updates all registry settings.

.EXAMPLE
PS> .\Remove-GamingOverlayError.ps1 -SkipAppRemoval

Leaves the application installed but still disables the registry links.
#>
[CmdletBinding(SupportsShouldProcess)]
param(
    [switch]$SkipAppRemoval,
    [switch]$SkipRegistryUpdates
)

function Test-IsAdministrator {
    $currentIdentity = [Security.Principal.WindowsIdentity]::GetCurrent()
    $principal = [Security.Principal.WindowsPrincipal]::new($currentIdentity)
    return $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

function Write-Step {
    param([string]$Message)
    Write-Host "[*] $Message" -ForegroundColor Cyan
}

function Write-Success {
    param([string]$Message)
    Write-Host "[✓] $Message" -ForegroundColor Green
}

function Write-WarningMessage {
    param([string]$Message)
    Write-Warning $Message
}

function Ensure-RegistryValue {
    param(
        [Parameter(Mandatory)] [string]$Path,
        [Parameter(Mandatory)] [string]$Name,
        [Parameter(Mandatory)] [object]$Value,
        [ValidateSet('String','ExpandString','Binary','DWord','MultiString','QWord')] [string]$Type = 'DWord'
    )

    if (-not (Test-Path $Path)) {
        New-Item -Path $Path -Force | Out-Null
    }

    New-ItemProperty -Path $Path -Name $Name -Value $Value -PropertyType $Type -Force | Out-Null
}

if (-not (Test-IsAdministrator)) {
    throw 'This script must be run from an elevated PowerShell session.'
}

if (-not $SkipAppRemoval) {
    Write-Step 'Checking for Microsoft.XboxGamingOverlay package'
    $package = Get-AppxPackage -Name 'Microsoft.XboxGamingOverlay' -ErrorAction SilentlyContinue
    if ($null -eq $package) {
        Write-WarningMessage 'Microsoft.XboxGamingOverlay is not installed. Nothing to remove.'
    }
    elseif ($PSCmdlet.ShouldProcess('Microsoft.XboxGamingOverlay', 'Remove-AppxPackage')) {
        try {
            Remove-AppxPackage -Package $package -ErrorAction Stop
            Write-Success 'Removed Microsoft.XboxGamingOverlay.'
        }
        catch {
            throw "Failed to remove Microsoft.XboxGamingOverlay: $($_.Exception.Message)"
        }
    }
} else {
    Write-WarningMessage 'Skipping Xbox Gaming Overlay removal as requested.'
}

if (-not $SkipRegistryUpdates) {
    Write-Step 'Disabling Game DVR capture features'
    $dvrSettings = @(
        @{ Path = 'HKCU:\SOFTWARE\Microsoft\Windows\CurrentVersion\GameDVR'; Name = 'AppCaptureEnabled'; Value = 0 },
        @{ Path = 'HKCU:\System\GameConfigStore'; Name = 'GameDVR_Enabled'; Value = 0 }
    )

    foreach ($setting in $dvrSettings) {
        if ($PSCmdlet.ShouldProcess($setting.Path, "Set $($setting.Name)")) {
            Ensure-RegistryValue -Path $setting.Path -Name $setting.Name -Value $setting.Value -Type 'DWord'
        }
    }

    Write-Step 'Redirecting Game Bar protocol handlers to systray.exe'
    $systrayPath = '"' + (Join-Path $env:SystemRoot 'System32\\systray.exe') + '"'
    $protocols = @(
        @{ Path = 'HKCR:\ms-gamebar'; DefaultValue = 'URL:ms-gamebar'; CommandPath = 'HKCR:\ms-gamebar\\shell\\open\\command' },
        @{ Path = 'HKCR:\ms-gamebarservices'; DefaultValue = 'URL:ms-gamebarservices'; CommandPath = 'HKCR:\ms-gamebarservices\\shell\\open\\command' }
    )

    foreach ($protocol in $protocols) {
        $path = $protocol.Path
        $commandPath = $protocol.CommandPath
        if ($PSCmdlet.ShouldProcess($path, 'Update protocol handler')) {
            Ensure-RegistryValue -Path $path -Name '(default)' -Value $protocol.DefaultValue -Type 'String'
            Ensure-RegistryValue -Path $path -Name 'URL Protocol' -Value '' -Type 'String'
            Ensure-RegistryValue -Path $path -Name 'NoOpenWith' -Value '' -Type 'String'
            Ensure-RegistryValue -Path $commandPath -Name '(default)' -Value $systrayPath -Type 'String'
        }
    }
    Write-Success 'Registry settings updated.'
} else {
    Write-WarningMessage 'Skipping registry updates as requested.'
}

Write-Success 'Gaming overlay remediation complete.'
