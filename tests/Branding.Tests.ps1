BeforeAll {
    $script:exportScript = Join-Path $PSScriptRoot '../scripts/Export-AdfsBranding.ps1'
    $script:themeScript = Join-Path $PSScriptRoot '../scripts/Set-AdfsBrandingTheme.ps1'
    $script:deployScript = Join-Path $PSScriptRoot '..\ADFSBranding2022\Deploy-AdfsBranding.ps1'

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
        $themeRoot = Join-Path $PSScriptRoot '..\ADFSBranding2022'
        & $script:themeScript -Action Create -Name Combined2022 -ManifestPath (Join-Path $themeRoot 'branding.psd1')
        Should -Invoke Set-AdfsWebTheme -Times 1 -Exactly -ParameterFilter {
            $TargetName -eq 'Combined2022' -and
            $RTLStyleSheetPath -eq (Join-Path (Get-Item $themeRoot).FullName 'css\style.rtl.css') -and
            $OnLoadScriptPath -eq (Join-Path (Get-Item $themeRoot).FullName 'script\onload.js') -and
            $Illustration.Path -eq (Join-Path (Get-Item $themeRoot).FullName 'illustration\background.jpg') -and
            @($AdditionalFileResource | Where-Object {
                $_.Uri -eq '/adfs/portal/illustration/background.jpg' -and $_.Path -eq $Illustration.Path
            }).Count -eq 1 -and
            $AdditionalFileResource.Count -eq 6
        }

        Should -Invoke Set-AdfsWebConfig -Times 0

        foreach ($file in @('css\style.css', 'css\style.rtl.css', 'illustration\illustration.png')) {
            (Get-FileHash (Join-Path $themeRoot $file)).Hash |
                Should -Be (Get-FileHash (Join-Path $PSScriptRoot "..\ExportedADFSTheme2022\$file")).Hash
        }
        foreach ($file in @('images\idp\idp.png', 'images\idp\localsts.png', 'images\Dept-Of-Defense-Logo.jpg')) {
            (Get-FileHash (Join-Path $themeRoot $file)).Hash |
                Should -Be (Get-FileHash (Join-Path $PSScriptRoot "..\OldAdfsCustomBranding2016\$file")).Hash
        }
        $baseScript = Get-Content (Join-Path $PSScriptRoot '..\ExportedADFSTheme2022\script\onload.js') -Raw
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

Describe 'Deploy-AdfsBranding' {
    BeforeEach {
        $global:adfsDeploymentTestState = @{
            ThemeExists = $false
            ActiveTheme = 'Previous'
            StagesRun = [System.Collections.Generic.List[string]]::new()
            BackupPath = Join-Path $TestDrive ([guid]::NewGuid().ToString())
            BrandingPath = Join-Path $PSScriptRoot '..\ADFSBranding2022'
        }
        Mock Get-AdfsWebTheme {
            [pscustomobject]@{ Name = 'default' }
            if ($global:adfsDeploymentTestState.ThemeExists) {
                [pscustomobject]@{ Name = 'ADFSBranding2022' }
            }
        }
        Mock Get-AdfsWebConfig { [pscustomobject]@{ ActiveThemeName = $global:adfsDeploymentTestState.ActiveTheme } }
        Mock Get-AdfsGlobalWebContent { [pscustomobject]@{ CompanyName = 'Example' } }
        Mock Export-AdfsWebTheme { $global:adfsDeploymentTestState.StagesRun.Add('Backup') }
        Mock New-AdfsWebTheme {
            $global:adfsDeploymentTestState.StagesRun.Add('Create')
            $global:adfsDeploymentTestState.ThemeExists = $true
        }
        Mock Set-AdfsWebTheme { $global:adfsDeploymentTestState.StagesRun.Add('Apply') }
        Mock Set-AdfsWebConfig {
            $global:adfsDeploymentTestState.StagesRun.Add('Activate')
            $global:adfsDeploymentTestState.ActiveTheme = $ActiveThemeName
        }
        Mock Read-Host { '' }
    }

    AfterAll {
        Remove-Variable -Name adfsDeploymentTestState -Scope Global
    }

    It 'backs up, creates and applies without activating by default' {
        & $script:deployScript -BackupPath $global:adfsDeploymentTestState.BackupPath
        ($global:adfsDeploymentTestState.StagesRun -join ',') | Should -Be 'Backup,Create,Apply'
        Should -Invoke Set-AdfsWebConfig -Times 0
        Should -Invoke Read-Host -Times 1 -Exactly -ParameterFilter { $Prompt -like 'Activate Theme*Now?*' }
        Get-Content (Join-Path $global:adfsDeploymentTestState.BackupPath 'WebConfig.txt') -Raw | Should -Match 'Previous'
    }

    It 'offers activation only after Apply succeeds and activates for <Answer>' -TestCases @(
        @{ Answer = 'y' }
        @{ Answer = ' Yes ' }
    ) {
        param($Answer)
        $global:adfsDeploymentTestState.ThemeExists = $true
        $global:adfsDeploymentTestState.ActivationAnswer = $Answer
        Mock Read-Host {
            ($global:adfsDeploymentTestState.StagesRun -join ',') | Should -Be 'Apply'
            $global:adfsDeploymentTestState.ActiveTheme | Should -Be 'Previous'
            $global:adfsDeploymentTestState.ActivationAnswer
        }

        & $script:deployScript -StartAt Apply

        ($global:adfsDeploymentTestState.StagesRun -join ',') | Should -Be 'Apply,Activate'
        $global:adfsDeploymentTestState.ActiveTheme | Should -Be 'ADFSBranding2022'
        Should -Invoke Read-Host -Times 1 -Exactly
    }

    It 'leaves the previous theme active when activation is declined' {
        $global:adfsDeploymentTestState.ThemeExists = $true
        Mock Read-Host { 'No' }

        & $script:deployScript -StartAt Apply

        ($global:adfsDeploymentTestState.StagesRun -join ',') | Should -Be 'Apply'
        $global:adfsDeploymentTestState.ActiveTheme | Should -Be 'Previous'
        Should -Invoke Set-AdfsWebConfig -Times 0
    }

    It 'reprompts for an invalid activation answer without activating' {
        $global:adfsDeploymentTestState.ThemeExists = $true
        $global:adfsDeploymentTestState.Answers = [System.Collections.Generic.Queue[string]]::new()
        $global:adfsDeploymentTestState.Answers.Enqueue('maybe')
        $global:adfsDeploymentTestState.Answers.Enqueue('n')
        Mock Read-Host { $global:adfsDeploymentTestState.Answers.Dequeue() }
        Mock Write-Warning { }

        & $script:deployScript -StartAt Apply

        Should -Invoke Read-Host -Times 2 -Exactly
        Should -Invoke Write-Warning -Times 1 -Exactly -ParameterFilter { $Message -like 'Enter Yes or No*' }
        Should -Invoke Set-AdfsWebConfig -Times 0
    }

    It 'updates an active theme live without deactivation or an activation prompt' {
        $global:adfsDeploymentTestState.ThemeExists = $true
        $global:adfsDeploymentTestState.ActiveTheme = 'ADFSBranding2022'
        Mock Write-Warning { }

        & $script:deployScript -StartAt Apply

        ($global:adfsDeploymentTestState.StagesRun -join ',') | Should -Be 'Apply'
        Should -Invoke Set-AdfsWebConfig -Times 0
        Should -Invoke Read-Host -Times 0
        Should -Invoke Write-Warning -Times 1 -Exactly -ParameterFilter { $Message -like '*already active*immediately*' }
    }

    It 'verifies activation after accepting the prompt' {
        $global:adfsDeploymentTestState.ThemeExists = $true
        Mock Read-Host { 'yes' }
        Mock Set-AdfsWebConfig { }

        { & $script:deployScript -StartAt Apply } | Should -Throw '*did not report*'
        Should -Invoke Set-AdfsWebConfig -Times 1 -Exactly
    }

    It 'activates only after all selected earlier stages succeed' {
        & $script:deployScript -BackupPath $global:adfsDeploymentTestState.BackupPath -StopAfter Activate
        ($global:adfsDeploymentTestState.StagesRun -join ',') | Should -Be 'Backup,Create,Apply,Activate'
        $global:adfsDeploymentTestState.ActiveTheme | Should -Be 'ADFSBranding2022'
        Should -Invoke Read-Host -Times 0
    }

    It 'stops after an apply failure and can retry without repeating earlier stages' {
        Mock Set-AdfsWebTheme { throw 'Resource import failed' }
        { & $script:deployScript -BackupPath $global:adfsDeploymentTestState.BackupPath -StopAfter Activate } |
            Should -Throw '*Resource import failed*'
        Should -Invoke Set-AdfsWebConfig -Times 0

        Mock Set-AdfsWebTheme { $global:adfsDeploymentTestState.StagesRun.Add('Apply') }
        & $script:deployScript -StartAt Apply -StopAfter Activate
        ($global:adfsDeploymentTestState.StagesRun -join ',') | Should -Be 'Backup,Create,Apply,Activate'
        Should -Invoke New-AdfsWebTheme -Times 1 -Exactly
        Should -Invoke Export-AdfsWebTheme -Times 1 -Exactly
    }

    It 'does not prompt for activation after an Apply failure or during a preview' {
        $global:adfsDeploymentTestState.ThemeExists = $true
        Mock Set-AdfsWebTheme { throw 'Resource import failed' }

        { & $script:deployScript -StartAt Apply } | Should -Throw '*Resource import failed*'
        & $script:deployScript -StartAt Apply -WhatIf
        & $script:deployScript -StartAt Apply -PreviewOnly $true

        Should -Invoke Read-Host -Times 0
        Should -Invoke Set-AdfsWebConfig -Times 0
    }

    It 'can activate an existing theme without reimporting resources or making a backup' {
        $global:adfsDeploymentTestState.ThemeExists = $true
        & $script:deployScript -StartAt Activate -StopAfter Activate
        ($global:adfsDeploymentTestState.StagesRun -join ',') | Should -Be 'Activate'
    }

    It 'keeps an existing theme when retrying from Create' {
        $global:adfsDeploymentTestState.ThemeExists = $true
        & $script:deployScript -StartAt Create
        ($global:adfsDeploymentTestState.StagesRun -join ',') | Should -Be 'Apply'
    }

    It 'does not modify AD FS or write a backup under WhatIf' {
        $backup = Join-Path $TestDrive 'preview'
        & $script:deployScript -BackupPath $backup -StopAfter Activate -WhatIf
        $global:adfsDeploymentTestState.StagesRun.Count | Should -Be 0
        Test-Path -LiteralPath $backup | Should -BeFalse
    }

    It 'rejects a reversed stage range or a missing prerequisite theme before making changes' {
        { & $script:deployScript -StartAt Activate } | Should -Throw '*StartAt must be*'
        { & $script:deployScript -StartAt Apply } | Should -Throw '*does not exist*'
        $global:adfsDeploymentTestState.StagesRun.Count | Should -Be 0
    }

    It 'reports an activation that did not take effect as a failure' {
        $global:adfsDeploymentTestState.ThemeExists = $true
        Mock Set-AdfsWebConfig { }
        { & $script:deployScript -StartAt Activate -StopAfter Activate } |
            Should -Throw '*did not report*'
    }

    It 'previews backup and activation without depending on the ProgramData environment variable' {
        $programData = $env:ProgramData
        try {
            $env:ProgramData = $null
            & $script:deployScript -WhatIf
            $global:adfsDeploymentTestState.ThemeExists = $true
            & $script:deployScript -StartAt Activate -StopAfter Activate -WhatIf
            $global:adfsDeploymentTestState.StagesRun.Count | Should -Be 0
        } finally {
            $env:ProgramData = $programData
        }
    }

    It 'can use an explicit branding folder when the script is invoked as in-memory content' {
        $content = [scriptblock]::Create((Get-Content -LiteralPath $script:deployScript -Raw))
        & $content -BrandingPath (Join-Path $PSScriptRoot '..\ADFSBranding2022') -WhatIf
        $global:adfsDeploymentTestState.StagesRun.Count | Should -Be 0
    }

    It 'prompts for the branding folder when selected content has no script location' {
        Mock Read-Host { $global:adfsDeploymentTestState.BrandingPath } -ParameterFilter {
            $Prompt -like 'Branding Folder*'
        }
        $content = [scriptblock]::Create((Get-Content -LiteralPath $script:deployScript -Raw))
        & $content -BrandingPath '' -StartAt Create -PreviewOnly $true
        Should -Invoke Read-Host -Times 1 -Exactly -ParameterFilter { $Prompt -like 'Branding Folder*' }
        $global:adfsDeploymentTestState.StagesRun.Count | Should -Be 0
    }

    It 'uses the current branding folder when an empty prompt accepts the displayed default' {
        Push-Location (Join-Path $PSScriptRoot '..\ADFSBranding2022')
        try {
            & $script:deployScript -BrandingPath '' -StartAt Create -PreviewOnly $true
        } finally {
            Pop-Location
        }
        Should -Invoke Read-Host -Times 1 -Exactly
        $global:adfsDeploymentTestState.StagesRun.Count | Should -Be 0
    }

    It 'prompts for blank stages and backup paths but not for prefilled settings' {
        & $script:deployScript -StartAt '' -StopAfter '' -BackupPath '' -PreviewOnly $true
        Should -Invoke Read-Host -Times 3 -Exactly
        $global:adfsDeploymentTestState.StagesRun.Count | Should -Be 0
    }

    It 'rejects invalid prompted stages before making changes' {
        Mock Read-Host { 'NotAStage' }
        { & $script:deployScript -StartAt '' -PreviewOnly $true } |
            Should -Throw '*must each be Backup, Create, Apply, or Activate*'
        $global:adfsDeploymentTestState.StagesRun.Count | Should -Be 0
    }

    It 'deploys and activates from a copied branding folder with no repository siblings' {
        $isolatedRoot = Join-Path $TestDrive ([guid]::NewGuid().ToString())
        New-Item -ItemType Directory -Path $isolatedRoot | Out-Null
        $package = Join-Path $isolatedRoot 'ADFSBranding2022'
        Copy-Item -LiteralPath $global:adfsDeploymentTestState.BrandingPath -Destination $package -Recurse
        $global:adfsDeploymentTestState.BrandingPath = $package
        Mock Read-Host {
            if ($Prompt -like 'Branding Folder*') {
                return $global:adfsDeploymentTestState.BrandingPath
            }
            if ($Prompt -like 'New Backup Folder*') {
                return $global:adfsDeploymentTestState.BackupPath
            }
            if ($Prompt -like 'Activate Theme*') {
                return ''
            }
            throw "Unexpected prompt: $Prompt"
        }
        $copiedDeployScript = Join-Path $package 'Deploy-AdfsBranding.ps1'
        $content = [scriptblock]::Create((Get-Content -LiteralPath $copiedDeployScript -Raw))
        & $content
        ($global:adfsDeploymentTestState.StagesRun -join ',') | Should -Be 'Backup,Create,Apply'
        Should -Invoke Read-Host -Times 3 -Exactly
        Should -Invoke Set-AdfsWebTheme -Times 1 -Exactly -ParameterFilter {
            $StyleSheet.Path -eq (Join-Path $package 'css\style.css') -and
            $OnLoadScriptPath -eq (Join-Path $package 'script\onload.js') -and
            @($AdditionalFileResource | Where-Object { -not $_.Path.StartsWith($package + '\') }).Count -eq 0
        }

        & $copiedDeployScript -StartAt Activate -StopAfter Activate
        ($global:adfsDeploymentTestState.StagesRun -join ',') | Should -Be 'Backup,Create,Apply,Activate'
    }
}
