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

`ADFSBranding2022` combines the unchanged exported Server 2022 base
stylesheets and browser workarounds with the legacy DoD logo, warning text,
AFCENT header logo, and claims-provider images. The original source folders
are unchanged. Custom layout rules live in `css\branding.css`; the custom code
is appended to `script\onload.js`. The warning remains visible above the sign-in
area on narrow screens, rather than disappearing with the default illustration.
The authentication forms, handlers, and claims-provider selection are not replaced.

The supplied Air Force background fills the page behind a larger, left-side DoD
seal and warning. The AFCENT sign-in panel has a blue border and an almost opaque
white background for readability. On smaller screens the warning stacks above
the panel. The background is deployed both as the theme illustration and as an
additional resource, because the custom layout hides the stock illustration
element. Replace `illustration\background.jpg` to change this background. The
supplied image is JPEG-optimized for deployment; the original exported
`illustration\illustration.png` remains unchanged and is not imported.

### Preview

These screenshots show the local preview fixture, not a live AD FS server.
The fixture displays provider selection only. Provider buttons use matching icon
and label columns, centered as a group inside each button, so different-length
provider names still line up. It does not add username/password fields.
Actual authentication methods remain controlled by AD FS and the selected
claims provider, not the branding.

#### Desktop Layout

![Desktop preview showing the DoD warning beside the AFCENT sign-in area and custom claims-provider icons.](docs/images/branding-desktop.png)

#### Mobile Layout

The warning stays visible above the sign-in area on narrow screens.

<img src="docs/images/branding-mobile.png" alt="Mobile preview showing the DoD warning above the AFCENT sign-in area and custom claims-provider icons." width="390">

### Deployment

Copy **only the complete `ADFSBranding2022` folder** to the AD FS server, for
example as `C:\ADFSBranding2022`. All deployment helpers are included in its
`scripts` subfolder; nothing outside the folder is required from this repository.
Use an approved elevated **Windows PowerShell** editor/session with the AD FS
module available.

```text
ADFSBranding2022\
    Deploy-AdfsBranding.ps1
    branding.psd1
    scripts\
        Export-AdfsBranding.ps1
        Set-AdfsBrandingTheme.ps1
    css\
    images\
    illustration\
    script\
```

The repository-root `scripts` entry points remain available for the general
examples above; they forward to these bundled helpers rather than keeping a
second implementation.

#### Editor Selection Workflow

Open `ADFSBranding2022\Deploy-AdfsBranding.ps1` in your approved editor. Edit
the default values in its `param(...)` settings block before running the
**entire script selection**, including that block. No console command or
command-line arguments are required.

| Setting | Initial Value | Purpose |
| --- | --- | --- |
| `Name` | `'ADFSBranding2022'` | Theme to create/update; keep the same name for retries. |
| `StartAt` | `'Backup'` | First stage to run. |
| `StopAfter` | `'Apply'` | Last scheduled stage; after Apply, an inactive theme offers an Activate Now prompt (default No). Select `'Activate'` to activate without that prompt. |
| `BrandingPath` | `$PSScriptRoot` | Saved file's folder; prompts if unavailable in selected code. You can set an absolute branding-folder path instead. |
| `BackupPath` | `''` | Prompts for a new backup folder when Backup is selected. |
| `PreviewOnly` | `$false` | Set to `$true` for the first run to validate without changing AD FS or writing a backup. |

Any blank name, stage, or required path is requested with `Read-Host`.
Press Enter to accept the default displayed in brackets. For a blank
`BrandingPath`, the default is the current working folder; it must contain the
branding materials and the included `scripts` subfolder.

After a successful preview, set `PreviewOnly` to `$false` and rerun the full
selection to back up, create, and apply. After Apply succeeds, an inactive theme
prompts `Activate Theme '<name>' Now? [y/N]`. Enter `y` or `yes` to activate it;
enter `n`, `no`, or press Enter to keep the current active theme unchanged.
An already-active theme is updated live, requires no deactivation, and skips
this prompt. To activate later, set **both**
`StartAt` and `StopAfter` to `'Activate'`. To retry a failed import, set
`StartAt` to `'Apply'` and `StopAfter` to `'Apply'` (or `'Activate'` to activate
after a successful retry). Leave `PreviewOnly` as `$false` for actual changes.

This workflow does not relax execution policy or application-control rules.
The helper scripts must also be permitted, signed, or approved as your
environment requires. If the editor does not support prompts, prefill every
required setting. A run ending at Apply requires an interactive activation
answer unless the target theme is already active. For unattended activation,
explicitly select `StopAfter = 'Activate'`.

#### Command-Line Workflow (Where Permitted)

```powershell
Set-Location C:\ADFSBranding2022

# Validate resources and preview the stages without changing AD FS or writing a backup.
.\Deploy-AdfsBranding.ps1 -WhatIf

# Back up the active theme, create ADFSBranding2022, and apply its resources.
# An inactive theme prompts to activate afterward; Enter defaults to No.
.\Deploy-AdfsBranding.ps1

# Activate separately, only when ready.
.\Deploy-AdfsBranding.ps1 -StartAt Activate -StopAfter Activate

# If Apply failed, fix the error and retry from Apply; no clone or backup is repeated.
.\Deploy-AdfsBranding.ps1 -StartAt Apply

# Or retry Apply and then activate only if Apply succeeds.
.\Deploy-AdfsBranding.ps1 -StartAt Apply -StopAfter Activate

# Limit a run to one stage, for example Backup.
.\Deploy-AdfsBranding.ps1 -StartAt Backup -StopAfter Backup

# Roll back to the previously active theme (record its name before deploying).
Set-AdfsWebConfig -ActiveThemeName '<previous-theme-name>'
```

The stages are **Backup -> Create -> Apply -> Activate**. `-StartAt` and
`-StopAfter` select an inclusive range; the default is Backup through Apply,
followed by an optional activation prompt for an inactive theme. Preview runs
(`-WhatIf` or `PreviewOnly = $true`) never prompt for activation. Runs ending at
Backup or Create do not offer activation. Use `-StopAfter Activate` to explicitly
include activation without the additional prompt.
`-Name` overrides the default theme name, `ADFSBranding2022`; use the same name
when retrying. `-BackupPath` overrides the default timestamped directory under
the Windows common application-data folder (normally
`C:\ProgramData\ADFSBrandingBackups`). This is resolved through Windows, not the
`ProgramData` environment variable, and offered as a prompt default only when
Backup is selected and `BackupPath` is blank.
The destination must not already exist; after a partial backup failure, choose
a new directory.

The script normally finds the branding files relative to its saved location,
not the current working directory. If the execution host does not supply the
script location, the script prompts for the branding folder. You can also
prefill `BrandingPath` in the settings block or supply it as an argument:

```powershell
# Run while in the folder containing branding.psd1.
.\Deploy-AdfsBranding.ps1 -BrandingPath (Get-Location).Path -WhatIf

# An explicit backup destination can also be supplied (it must be new).
.\Deploy-AdfsBranding.ps1 -BrandingPath (Get-Location).Path `
    -BackupPath "C:\ADFS-Backups\$(Get-Date -Format yyyyMMdd-HHmmss)" -WhatIf
```

The script stops on the first error and reports the failed stage. Create keeps
an existing named theme instead of cloning it again; Apply reapplies every
manifest resource, making retries safe after a partial import. Starting at a
later stage assumes earlier stages already succeeded; no automatic checkpoint
is inferred. In particular, activation-only runs do not verify a previous Apply.
Backups include the previously active theme name in `WebConfig.txt`.

**Updating a theme that is already active changes the live sign-in experience
immediately, even when Activate is not selected.** Test on a staging farm first.
No deactivation is required to update a theme. To stage changes without affecting
live sign-in, deploy under a different theme name and activate it when ready.
The deployment does not change authentication policy or claims-provider routing.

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
