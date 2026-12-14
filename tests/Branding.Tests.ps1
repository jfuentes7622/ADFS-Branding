BeforeAll {
    $script:exportScript = Join-Path $PSScriptRoot '../scripts/Export-AdfsBranding.ps1'
    $script:themeScript = Join-Path $PSScriptRoot '../scripts/Set-AdfsBrandingTheme.ps1'

    function global:Get-AdfsWebConfig { }
    function global:Get-AdfsGlobalWebContent { }
    function global:Get-AdfsWebTheme { param($Name) }
    function global:Export-AdfsWebTheme { param($Name, $DirectoryPath) }
    function global:New-AdfsWebTheme { param($Name, $SourceName) }
    function global:Set-AdfsWebTheme {
        param($TargetName, $StyleSheet, $RTLStyleSheetPath, $OnLoadScriptPath, $Logo, $Illustration, $AdditionalFileResource)
    }
    function global:Set-AdfsWebConfig { param($ActiveThemeName) }
}

Describe 'Export-AdfsBranding' {
    BeforeEach {
        Mock Get-AdfsWebConfig { [pscustomobject]@{ ActiveThemeName = 'Active'; Setting = 'config value' } }
        Mock Get-AdfsWebTheme { [pscustomobject]@{ Name = $Name; Setting = 'theme value' } }
        Mock Get-AdfsGlobalWebContent { [pscustomobject]@{ CompanyName = 'Example' } }
        Mock Export-AdfsWebTheme { }
    }

    It 'exports the active theme and saves separate configuration snapshots' {
        $destination = Join-Path $TestDrive 'backup'
        & $script:exportScript -DirectoryPath $destination
        Should -Invoke Export-AdfsWebTheme -Times 1 -Exactly -ParameterFilter { $Name -eq 'Active' -and $DirectoryPath -eq $destination }
        Get-Content (Join-Path $destination 'WebConfig.txt') -Raw | Should -Match 'config value'
        Get-Content (Join-Path $destination 'GlobalWebContent.txt') -Raw | Should -Match 'Example'
        Get-Content (Join-Path $destination 'ThemeDetails.txt') -Raw | Should -Match 'theme value'
    }

    It 'exports the requested named theme' {
        & $script:exportScript -DirectoryPath (Join-Path $TestDrive 'named') -Name 'Other'
        Should -Invoke Export-AdfsWebTheme -Times 1 -Exactly -ParameterFilter { $Name -eq 'Other' }
    }

    It 'refuses to overwrite a backup' {
        { & $script:exportScript -DirectoryPath $TestDrive } | Should -Throw '*already exists*'
        Should -Invoke Export-AdfsWebTheme -Times 0
    }
}

Describe 'Set-AdfsBrandingTheme' {
    BeforeEach {
        Mock Get-AdfsWebTheme { @([pscustomobject]@{ Name = 'default' }, [pscustomobject]@{ Name = 'Existing' }) }
        Mock New-AdfsWebTheme { }
        Mock Set-AdfsWebTheme { }
        Mock Set-AdfsWebConfig { }
        Set-Content -LiteralPath (Join-Path $TestDrive 'style.css') -Value 'body {}'
        Set-Content -LiteralPath (Join-Path $TestDrive 'onload.js') -Value '// script'
        Set-Content -LiteralPath (Join-Path $TestDrive 'extra.css') -Value 'body {}'
        Set-Content -LiteralPath (Join-Path $TestDrive 'theme.psd1') -Value @"
@{
    StyleSheet = 'style.css'
    OnLoadScript = 'onload.js'
    AdditionalFileResources = @(@{ Uri = '/adfs/portal/css/extra.css'; Path = 'extra.css' })
}
"@
    }

    It 'creates from default, applies resolved resources, and activates when requested' {
        & $script:themeScript -Action Create -Name Custom -ManifestPath (Join-Path $TestDrive 'theme.psd1') -Activate
        Should -Invoke New-AdfsWebTheme -Times 1 -Exactly -ParameterFilter { $Name -eq 'Custom' -and $SourceName -eq 'default' }
        Should -Invoke Set-AdfsWebTheme -Times 1 -Exactly -ParameterFilter {
            $TargetName -eq 'Custom' -and $StyleSheet.Path -eq (Join-Path $TestDrive 'style.css') -and
            $OnLoadScriptPath -eq (Join-Path $TestDrive 'onload.js') -and
            $AdditionalFileResource[0].Uri -eq '/adfs/portal/css/extra.css' -and
            $AdditionalFileResource[0].Path -eq (Join-Path $TestDrive 'extra.css')
        }
        Should -Invoke Set-AdfsWebConfig -Times 1 -Exactly -ParameterFilter { $ActiveThemeName -eq 'Custom' }
    }

    It 'updates an existing theme without creating or activating it' {
        & $script:themeScript -Action Update -Name Existing -ManifestPath (Join-Path $TestDrive 'theme.psd1')
        Should -Invoke Set-AdfsWebTheme -Times 1 -Exactly
        Should -Invoke New-AdfsWebTheme -Times 0
        Should -Invoke Set-AdfsWebConfig -Times 0
    }

    It 'resolves and applies the combined Server 2022 theme without activating or changing source assets' {
        $themeRoot = Join-Path $PSScriptRoot '..\CombinedADFSBranding2022'
        & $script:themeScript -Action Create -Name Combined2022 -ManifestPath (Join-Path $themeRoot 'branding.psd1')
        Should -Invoke Set-AdfsWebTheme -Times 1 -Exactly -ParameterFilter {
            $TargetName -eq 'Combined2022' -and
            $RTLStyleSheetPath -eq (Join-Path (Get-Item $themeRoot).FullName 'css\style.rtl.css') -and
            $OnLoadScriptPath -eq (Join-Path (Get-Item $themeRoot).FullName 'script\onload.js') -and
            $AdditionalFileResource.Count -eq 5
        }
        Should -Invoke Set-AdfsWebConfig -Times 0

        foreach ($file in @('css\style.css', 'css\style.rtl.css', 'illustration\illustration.png')) {
            (Get-FileHash (Join-Path $themeRoot $file)).Hash |
                Should -Be (Get-FileHash (Join-Path $PSScriptRoot "..\ExportedADFSTheme\$file")).Hash
        }
        foreach ($file in @('images\idp\idp.png', 'images\idp\localsts.png', 'images\Dept-Of-Defense-Logo.jpg')) {
            (Get-FileHash (Join-Path $themeRoot $file)).Hash |
                Should -Be (Get-FileHash (Join-Path $PSScriptRoot "..\OldAdfsCustomBranding\$file")).Hash
        }
        $baseScript = Get-Content (Join-Path $PSScriptRoot '..\ExportedADFSTheme\script\onload.js') -Raw
        (Get-Content (Join-Path $themeRoot 'script\onload.js') -Raw).StartsWith($baseScript.TrimEnd()) |
            Should -BeTrue
    }

    It 'clones a specified existing source theme' {
        & $script:themeScript -Action Create -Name Custom -SourceName Existing
        Should -Invoke New-AdfsWebTheme -Times 1 -Exactly -ParameterFilter { $Name -eq 'Custom' -and $SourceName -eq 'Existing' }
        Should -Invoke Set-AdfsWebTheme -Times 0
    }

    It 'rejects duplicate, missing, and unknown source themes' {
        { & $script:themeScript -Action Create -Name Existing } | Should -Throw '*already exists*'
        { & $script:themeScript -Action Update -Name Missing -Activate } | Should -Throw '*does not exist*'
        { & $script:themeScript -Action Create -Name Custom -SourceName Missing } | Should -Throw '*does not exist*'
        Should -Invoke New-AdfsWebTheme -Times 0
        Should -Invoke Set-AdfsWebConfig -Times 0
    }

    It 'rejects unknown manifest keys before modifying the theme' {
        Set-Content -LiteralPath (Join-Path $TestDrive 'invalid.psd1') -Value "@{ StylesheetTypo = 'style.css' }"
        { & $script:themeScript -Action Create -Name Custom -ManifestPath (Join-Path $TestDrive 'invalid.psd1') } | Should -Throw '*Unknown manifest key*'
        Should -Invoke New-AdfsWebTheme -Times 0
    }

    It 'can activate an existing theme without a manifest' {
        & $script:themeScript -Action Update -Name Existing -Activate
        Should -Invoke Set-AdfsWebTheme -Times 0
        Should -Invoke Set-AdfsWebConfig -Times 1 -Exactly
    }

    It 'does not modify the default theme' {
        { & $script:themeScript -Action Update -Name default -Activate } | Should -Throw '*default theme cannot be modified*'
        Should -Invoke Set-AdfsWebConfig -Times 0
    }

    It 'validates files before creating a theme' {
        Remove-Item (Join-Path $TestDrive 'extra.css')
        { & $script:themeScript -Action Create -Name Custom -ManifestPath (Join-Path $TestDrive 'theme.psd1') -Activate } | Should -Throw
        Should -Invoke New-AdfsWebTheme -Times 0
        Should -Invoke Set-AdfsWebConfig -Times 0
    }

    It 'does not activate after a resource update fails' {
        Mock Set-AdfsWebTheme { throw 'AD FS failed' }
        { & $script:themeScript -Action Create -Name Custom -ManifestPath (Join-Path $TestDrive 'theme.psd1') -Activate } | Should -Throw '*AD FS failed*'
        Should -Invoke Set-AdfsWebConfig -Times 0
    }

    It 'does not change AD FS under WhatIf' {
        & $script:themeScript -Action Create -Name Custom -ManifestPath (Join-Path $TestDrive 'theme.psd1') -Activate -WhatIf
        Should -Invoke New-AdfsWebTheme -Times 0
        Should -Invoke Set-AdfsWebTheme -Times 0
        Should -Invoke Set-AdfsWebConfig -Times 0
    }
}
