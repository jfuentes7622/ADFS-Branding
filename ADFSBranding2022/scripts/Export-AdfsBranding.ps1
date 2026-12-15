[CmdletBinding()]
param(
    [Parameter(Mandatory)]
    [string] $DirectoryPath,

    [string] $Name
)

$ErrorActionPreference = 'Stop'

$webConfig = Get-AdfsWebConfig
if ([string]::IsNullOrWhiteSpace($Name)) {
    $Name = $webConfig.ActiveThemeName
}

$theme = Get-AdfsWebTheme -Name $Name
$content = Get-AdfsGlobalWebContent

if (Test-Path -LiteralPath $DirectoryPath) {
    throw "The backup directory already exists: $DirectoryPath. Choose a new directory to avoid overwriting a backup."
}

$directory = New-Item -ItemType Directory -Path $DirectoryPath
Export-AdfsWebTheme -Name $Name -DirectoryPath $directory.FullName
$webConfig | Format-List * | Out-File -LiteralPath (Join-Path $directory.FullName 'WebConfig.txt')
$content | Format-List * | Out-File -LiteralPath (Join-Path $directory.FullName 'GlobalWebContent.txt')
$theme | Format-List * | Out-File -LiteralPath (Join-Path $directory.FullName 'ThemeDetails.txt')

Write-Host "Exported theme '$Name' and configuration snapshots to $($directory.FullName)."
