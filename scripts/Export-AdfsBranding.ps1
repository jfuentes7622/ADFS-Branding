[CmdletBinding()]
param(
    [Parameter(Mandatory)]
    [string] $DirectoryPath,

    [string] $Name
)

$ErrorActionPreference = 'Stop'
& (Join-Path $PSScriptRoot '..\ADFSBranding2022\scripts\Export-AdfsBranding.ps1') @PSBoundParameters
