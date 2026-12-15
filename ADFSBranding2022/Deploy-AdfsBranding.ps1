<#
.SYNOPSIS
Deploys the adjacent branding manifest in restartable stages.
.DESCRIPTION
Runs Backup, Create, Apply, and optionally Activate in order. StartAt resumes at
a stage; StopAfter limits the run. After Apply, an inactive theme can be activated
at a Yes/No prompt (default No). Selecting Activate explicitly skips that prompt.
Active themes are updated live without deactivation.
Requires the bundled scripts subfolder and the AD FS PowerShell module.
Use elevated Windows PowerShell on an AD FS server.
For editor selection execution, edit the defaults below and run the entire
script selection. Blank settings are prompted for. Set PreviewOnly to $true
for a dry run. Existing execution policies and helper-script restrictions apply.
.EXAMPLE
.\Deploy-AdfsBranding.ps1 -WhatIf
.EXAMPLE
.\Deploy-AdfsBranding.ps1
.EXAMPLE
.\Deploy-AdfsBranding.ps1 -StartAt Apply -StopAfter Activate
.EXAMPLE
.\Deploy-AdfsBranding.ps1 -StartAt Activate -StopAfter Activate
#>
# Edit the defaults in this block before running the complete selection.
[CmdletBinding(SupportsShouldProcess)]
param(
    [string] $Name = 'ADFSBranding2022',

    [string] $StartAt = 'Backup',

    [string] $StopAfter = 'Apply',

    [string] $BackupPath = '',

    [string] $BrandingPath = $PSScriptRoot,

    [bool] $PreviewOnly = $false
)

$ErrorActionPreference = 'Stop'

function Read-DeploymentSetting([string] $Value, [string] $Label, [string] $DefaultValue) {
    if (-not [string]::IsNullOrWhiteSpace($Value)) {
        return $Value
    }
    $answer = Read-Host "$Label [$DefaultValue]"
    if ([string]::IsNullOrWhiteSpace($answer)) {
        $answer = $DefaultValue
    }
    if ([string]::IsNullOrWhiteSpace($answer)) {
        throw "$Label is required. Set it in the settings block or enter it when prompted."
    }
    return $answer
}

$Name = Read-DeploymentSetting $Name 'Theme Name' 'ADFSBranding2022'
$StartAt = Read-DeploymentSetting $StartAt 'Start At (Backup, Create, Apply, Activate)' 'Backup'
$StopAfter = Read-DeploymentSetting $StopAfter 'Stop After (Backup, Create, Apply, Activate)' 'Apply'
$stages = @('Backup', 'Create', 'Apply', 'Activate')
$stageIndex = @{ Backup = 0; Create = 1; Apply = 2; Activate = 3 }
if ($StartAt -notin $stages -or $StopAfter -notin $stages) {
    throw 'StartAt and StopAfter must each be Backup, Create, Apply, or Activate.'
}
if ($stageIndex[$StartAt] -gt $stageIndex[$StopAfter]) {
    throw 'StartAt must be at or before StopAfter. For activation only, specify both as Activate.'
}
if ($Name -eq 'default') {
    throw 'The built-in default theme cannot be modified. Choose a custom theme name.'
}
$selectedStages = @($stages[$stageIndex[$StartAt]..$stageIndex[$StopAfter]])
$BrandingPath = Read-DeploymentSetting $BrandingPath 'Branding Folder Containing branding.psd1' (Get-Location).Path
$brandingDirectory = Get-Item -LiteralPath $BrandingPath
if (-not $brandingDirectory.PSIsContainer) {
    throw "BrandingPath must be a folder containing branding.psd1: $BrandingPath"
}
$themeScript = (Get-Item -LiteralPath (Join-Path $brandingDirectory.FullName 'scripts\Set-AdfsBrandingTheme.ps1')).FullName
if ('Backup' -in $selectedStages) {
    if ([string]::IsNullOrWhiteSpace($BackupPath)) {
        $backupRoot = [Environment]::GetFolderPath([Environment+SpecialFolder]::CommonApplicationData)
        $defaultBackupPath = ''
        if (-not [string]::IsNullOrWhiteSpace($backupRoot)) {
            $defaultBackupPath = Join-Path $backupRoot "ADFSBrandingBackups\$(Get-Date -Format 'yyyyMMdd-HHmmss-fff')"
        }
        $BackupPath = Read-DeploymentSetting $BackupPath 'New Backup Folder' $defaultBackupPath
    }
    $exportScript = (Get-Item -LiteralPath (Join-Path $brandingDirectory.FullName 'scripts\Export-AdfsBranding.ps1')).FullName
}
$manifestPath = Join-Path $brandingDirectory.FullName 'branding.psd1'
$exists = @(Get-AdfsWebTheme | Where-Object { $_.Name -eq $Name }).Count -gt 0
if (-not $exists -and $stageIndex[$StartAt] -gt $stageIndex.Create) {
    throw "Theme '$Name' does not exist. Start at Create first."
}

if ('Create' -in $selectedStages -or 'Apply' -in $selectedStages) {
    Write-Host 'Validating the manifest and resources without making changes.'
    $validationAction = if ($exists) { 'Update' } else { 'Create' }
    & $themeScript -Action $validationAction -Name $Name -ManifestPath $manifestPath -WhatIf
}

Write-Host "Selected stages: $($selectedStages -join ' -> ')"
if ($PreviewOnly) {
    Write-Host 'Preview only. No deployment stages were executed.'
    return
}
if (-not $PSCmdlet.ShouldProcess($Name, "Run deployment stages: $($selectedStages -join ' -> ')")) {
    return
}

if ($StopAfter -eq 'Apply') {
    $selectedStages += 'Activate'
}

foreach ($stage in $selectedStages) {
    if ($stage -eq 'Activate' -and $StopAfter -eq 'Apply') {
        if ((Get-AdfsWebConfig).ActiveThemeName -eq $Name) {
            Write-Host "Theme '$Name' is already active; no activation is needed."
            continue
        }
        do {
            $answer = (Read-Host "Activate Theme '$Name' Now? [y/N]").Trim()
            $validAnswer = $answer -in @('', 'y', 'yes', 'n', 'no')
            if (-not $validAnswer) {
                Write-Warning 'Enter Yes or No. Press Enter to leave the theme inactive.'
            }
        } while (-not $validAnswer)
        if ($answer -notin @('y', 'yes')) {
            Write-Host "Theme '$Name' was updated but not activated. The currently active theme is unchanged."
            continue
        }
        $StopAfter = 'Activate'
    }
    Write-Host "Starting stage: $stage"
    try {
        switch ($stage) {
            # Back up the currently active theme, not the new deployment target.
            'Backup' {
                & $exportScript -DirectoryPath $BackupPath
                Write-Host "Rollback configuration is recorded in: $(Join-Path $BackupPath 'WebConfig.txt')"
            }
            'Create' {
                if ($exists) {
                    Write-Host "Theme '$Name' already exists; keeping it for the Apply stage."
                } else {
                    & $themeScript -Action Create -Name $Name -Confirm:$false
                }
            }
            'Apply' {
                if ((Get-AdfsWebConfig).ActiveThemeName -eq $Name) {
                    Write-Warning "Theme '$Name' is already active. Resource updates affect sign-in immediately."
                }
                & $themeScript -Action Update -Name $Name -ManifestPath $manifestPath -Confirm:$false
            }
            'Activate' {
                & $themeScript -Action Update -Name $Name -Activate -Confirm:$false
                if ((Get-AdfsWebConfig).ActiveThemeName -ne $Name) {
                    throw "AD FS did not report '$Name' as the active theme."
                }
            }
        }
    } catch {
        Write-Warning "Stage '$stage' failed. Correct the error, set Name to '$($Name.Replace("'", "''"))', BrandingPath to '$($brandingDirectory.FullName.Replace("'", "''"))', StartAt to '$stage', and StopAfter to '$StopAfter' in the settings block, then rerun the complete selection. If Backup failed, use a new unused BackupPath."
        throw
    }
    Write-Host "Completed stage: $stage"
}
