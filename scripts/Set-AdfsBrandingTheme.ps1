[CmdletBinding(SupportsShouldProcess)]
param(
    [Parameter(Mandatory)]
    [ValidateNotNullOrEmpty()]
    [string] $Name,

    [Parameter(Mandatory)]
    [ValidateSet('Create', 'Update')]
    [string] $Action,

    [string] $SourceName = 'default',

    [string] $ManifestPath,

    [switch] $Activate
)

$ErrorActionPreference = 'Stop'
& (Join-Path $PSScriptRoot '..\ADFSBranding2022\scripts\Set-AdfsBrandingTheme.ps1') @PSBoundParameters
