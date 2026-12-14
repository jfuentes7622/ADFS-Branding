# AD FS Branding

This project is a place to keep custom AD FS branding files and manage themes on
Windows Server 2022 and later. Run the scripts in an elevated Windows PowerShell
session on an AD FS server with the AD FS PowerShell module installed and
administrative permissions. Back up the farm before making changes.

## Export and back up a theme

```powershell
# Inspect the farm.
Get-AdfsWebConfig
Get-AdfsWebTheme
Get-AdfsGlobalWebContent | Format-List *

# Export the active theme to a new directory.
.\scripts\Export-AdfsBranding.ps1 -DirectoryPath C:\ADFSThemeBackup

# Or export a named theme.
.\scripts\Export-AdfsBranding.ps1 -Name CorpTheme -DirectoryPath C:\CorpThemeBackup
```

The destination must not already exist. `Export-AdfsWebTheme` writes the theme
resources there; `WebConfig.txt`, `GlobalWebContent.txt`, and `ThemeDetails.txt`
are human-readable snapshots. Global web content is **not** included in the
theme export, and these snapshots are not automatic restore files. Protect the
backup because it may contain internal configuration. To restore global text,
review the snapshot and apply the desired values with
`Set-AdfsGlobalWebContent`.

## Create or update a custom theme

Place the branding files in this project or another directory accessible from
the AD FS server. Create a PowerShell data file, for example
`C:\ADFS-Branding\branding.psd1`, containing only the resources to change:

```powershell
@{
    StyleSheet = 'css\style.css'
    # RTLStyleSheet = 'css\rtl.css'
    OnLoadScript = 'script\onload.js'
    Logo = 'images\logo.png'
    # Illustration = 'images\illustration.png'
    AdditionalFileResources = @(
        @{ Uri = '/adfs/portal/css/bootstrap.min.css'; Path = 'css\bootstrap.min.css' }
        @{ Uri = '/adfs/portal/images/banner.png'; Path = 'images\banner.png' }
    )
}
```

Paths are relative to the data file unless absolute. Remove entries for files
you do not intend to change. The stylesheet, logo, and illustration entries
apply to the invariant locale. Additional resources use the URI referenced by
your CSS or JavaScript. For modern AD FS, `OnLoadScript` uses
`-OnLoadScriptPath`; begin with the exported `script\onload.js` when customizing
it. Exported resources are not automatically imported: select the files and
resource URIs you want in the manifest, including additional resources.

```powershell
# Preview first; this does not create or activate a theme.
.\scripts\Set-AdfsBrandingTheme.ps1 -Action Create -Name CorpTheme `
    -ManifestPath C:\ADFS-Branding\branding.psd1 -Activate -WhatIf

# Clone default, apply the selected files, then activate.
.\scripts\Set-AdfsBrandingTheme.ps1 -Action Create -Name CorpTheme `
    -ManifestPath C:\ADFS-Branding\branding.psd1 -Activate

# Apply selected changes to an existing theme without changing the active theme.
.\scripts\Set-AdfsBrandingTheme.ps1 -Action Update -Name CorpTheme `
    -ManifestPath C:\ADFS-Branding\branding.psd1

# Activate an existing theme, or revert to the built-in default.
.\scripts\Set-AdfsBrandingTheme.ps1 -Action Update -Name CorpTheme -Activate
Set-AdfsWebConfig -ActiveThemeName default
```

`Create` clones `default` unless `-SourceName` names another existing theme.
It can also be used without a manifest to make an unmodified clone. `Update`
leaves unspecified resources unchanged; it does not remove resources. The
built-in `default` theme cannot be modified. The scripts validate referenced
files before changing AD FS, but a failed AD FS operation can leave a newly
created or partially updated theme; activation happens only after the resource
changes succeed. Back up before updating, and verify the sign-in experience
before and after activation.

Global text is farm-wide, not part of an individual theme. Change it separately,
only when intended, for example:

```powershell
Set-AdfsGlobalWebContent -CompanyName 'Contoso'
```

Relying-party claims-provider selection and intranet authentication settings are
also separate from branding and are not changed by these scripts.

## Combined Server 2022 Branding

`CombinedADFSBranding2022` combines the unchanged exported Server 2022 base
stylesheets and browser workarounds with the legacy DoD logo, warning text,
AFCENT header logo, and claims-provider images. The original source folders
are unchanged. Custom layout rules live in `css\branding.css`; the custom code
is appended to `script\onload.js`. The warning remains visible above the sign-in
area on narrow screens, rather than disappearing with the default illustration.
The authentication forms, handlers, and claims-provider selection are not replaced.

### Preview

These screenshots show the local preview fixture, not a live AD FS server.
The fixture displays provider selection only, with centered logos and matching
icon/text columns for both providers. It does not add username/password fields.
Actual authentication methods remain controlled by AD FS and the selected
claims provider, not the branding.

#### Desktop Layout

![Desktop preview showing the DoD warning beside the AFCENT sign-in area and custom claims-provider icons.](docs/images/branding-desktop.png)

#### Mobile Layout

The warning stays visible above the sign-in area on narrow screens.

<img src="docs/images/branding-mobile.png" alt="Mobile preview showing the DoD warning above the AFCENT sign-in area and custom claims-provider icons." width="390">

### Deployment

Run from the repository root in an elevated Windows PowerShell session on the
AD FS server, after backing up:

```powershell
.\scripts\Set-AdfsBrandingTheme.ps1 -Action Create -Name AFCENT-Custom-2022 `
    -ManifestPath .\CombinedADFSBranding2022\branding.psd1 -WhatIf

# Create without activating; test in a staging farm first.
.\scripts\Set-AdfsBrandingTheme.ps1 -Action Create -Name AFCENT-Custom-2022 `
    -ManifestPath .\CombinedADFSBranding2022\branding.psd1

# Activate only when ready.
.\scripts\Set-AdfsBrandingTheme.ps1 -Action Update -Name AFCENT-Custom-2022 -Activate

# Roll back to the previously active theme (record its name before deploying).
Set-AdfsWebConfig -ActiveThemeName '<previous-theme-name>'
```

### Migration Issues And Checks

- Do not run the old `ADFSPSExecute.ps1`: it activates and then immediately
  reverts the theme, and includes farm-wide text, links, relying-party, and
  intranet-authentication changes. None are applied by the combined manifest.
- Legacy jQuery/Bootstrap are not needed and are not imported. Native JavaScript
  avoids their load-order race and the old `this.URL` failure.
- The legacy warning body is preserved, not certified as current approved DoD
  wording. Have the responsible authority review it before deployment. This
  remains an informational warning, not a new acknowledgment/consent gate.
- Classification banners were disabled in the legacy configuration and remain
  disabled. Their copied image files are retained for reference but not imported.
- Claims-provider icons use the old `idp.png` and `localsts.png`; the exported
  `otherorganizations.png` is retained. Verify each provider's actual resource URI
  on the farm; provider-specific resources may need additional manifest entries.
- The legacy AFCENT header logo exceeds the base stylesheet's recommended
  10 kB logo size. It is retained for fidelity and visually constrained; consider
  an approved optimized image before production.
- Both LTR and RTL exports use the shared custom layout. The English warning
  explicitly stays LTR. Verify RTL/localized pages if used.
- Validate real Server 2022 HRD, forms authentication, MFA, password change,
  error pages, keyboard focus, high contrast, and mobile layouts before activation.
  A local fixture cannot validate actual AD FS markup or authentication behavior.

## Tests

With Pester 5 installed, run `Invoke-Pester -Path .\tests\Branding.Tests.ps1`.
The tests mock AD FS commands and do not replace verification on an AD FS farm.
