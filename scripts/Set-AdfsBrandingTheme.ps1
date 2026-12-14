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

if ($Name -eq 'default') {
    throw "The built-in default theme cannot be modified. Choose a custom theme name."
}
if ($Action -eq 'Update' -and $PSBoundParameters.ContainsKey('SourceName')) {
    throw 'SourceName is only used when creating a theme.'
}

$parameters = @{ TargetName = $Name }
if ($ManifestPath) {
    $manifestFile = Get-Item -LiteralPath $ManifestPath
    $manifest = Import-PowerShellDataFile -LiteralPath $manifestFile.FullName
    $allowedKeys = @('StyleSheet', 'RTLStyleSheet', 'OnLoadScript', 'Logo', 'Illustration', 'AdditionalFileResources')
    foreach ($key in $manifest.Keys) {
        if ($key -notin $allowedKeys) {
            throw "Unknown manifest key: $key"
        }
    }

    function Resolve-AssetPath([object] $Path) {
        if ($Path -isnot [string] -or [string]::IsNullOrWhiteSpace($Path)) {
            throw 'Each asset path must be a non-empty string.'
        }
        if (-not [System.IO.Path]::IsPathRooted($Path)) {
            $Path = Join-Path $manifestFile.DirectoryName $Path
        }
        $file = Get-Item -LiteralPath $Path
        if ($file.PSIsContainer) {
            throw "Asset must be a file: $Path"
        }
        return $file.FullName
    }

    foreach ($key in @('StyleSheet', 'Logo', 'Illustration')) {
        if ($manifest.ContainsKey($key)) {
            $parameters[$key] = @{ Path = (Resolve-AssetPath $manifest[$key]) }
        }
    }
    foreach ($mapping in @(@('RTLStyleSheet', 'RTLStyleSheetPath'), @('OnLoadScript', 'OnLoadScriptPath'))) {
        if ($manifest.ContainsKey($mapping[0])) {
            $parameters[$mapping[1]] = Resolve-AssetPath $manifest[$mapping[0]]
        }
    }
    if ($manifest.ContainsKey('AdditionalFileResources')) {
        $resources = @()
        foreach ($resource in $manifest.AdditionalFileResources) {
            if ($resource -isnot [hashtable] -or $resource.Keys.Count -ne 2 -or
                -not $resource.ContainsKey('Uri') -or -not $resource.ContainsKey('Path') -or
                $resource.Uri -isnot [string] -or [string]::IsNullOrWhiteSpace($resource.Uri)) {
                throw 'Each additional resource must contain only a non-empty Uri and a Path.'
            }
            $resources += @{ Uri = $resource.Uri; Path = (Resolve-AssetPath $resource.Path) }
        }
        if ($resources.Count -gt 0) {
            $parameters.AdditionalFileResource = $resources
        }
    }
}

if ($Action -eq 'Update' -and $parameters.Count -eq 1 -and -not $Activate) {
    throw 'Specify a manifest with resources to update, or use Activate.'
}

$themes = @(Get-AdfsWebTheme)
$existing = @($themes | Where-Object { $_.Name -eq $Name })
if ($Action -eq 'Create') {
    if ($existing.Count -gt 0) {
        throw "Theme '$Name' already exists. Use Update instead."
    }
    if (@($themes | Where-Object { $_.Name -eq $SourceName }).Count -eq 0) {
        throw "Source theme '$SourceName' does not exist."
    }
} elseif ($existing.Count -eq 0) {
    throw "Theme '$Name' does not exist. Use Create instead."
}

if ($PSCmdlet.ShouldProcess($Name, "$Action AD FS theme$(if ($Activate) { ' and activate it' })")) {
    if ($Action -eq 'Create') {
        New-AdfsWebTheme -Name $Name -SourceName $SourceName
    }
    if ($parameters.Count -gt 1) {
        Set-AdfsWebTheme @parameters
    }
    if ($Activate) {
        Set-AdfsWebConfig -ActiveThemeName $Name
    }
}
