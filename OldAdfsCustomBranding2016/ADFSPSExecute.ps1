$theme = "AFCENT-Custom"
$path = "C:\ADFS Branding\" #local folder on ADFS machine

New-AdfsWebTheme -Name $theme -SourceName default

#load the JS

Set-AdfsWebTheme -TargetName $theme -AdditionalFileResource @{Uri='/adfs/portal/script/bootstrap.min.js';path=($path + 'js\bootstrap.min.js')}  

Set-AdfsWebTheme -TargetName $theme -AdditionalFileResource @{Uri='/adfs/portal/script/jquery-1.10.2.min.js';path=($path + 'js\jquery-1.10.2.min.js')}  

Set-AdfsWebTheme -TargetName $theme -AdditionalFileResource @{Uri='/adfs/portal/script/onload.js';path=($path + 'js\onload.js')}  

#load images

Set-AdfsWebTheme -TargetName $theme -AdditionalFileResource @{Uri='/adfs/portal/images/ReleasableBannerFVEY.png';path=($path + 'images\ReleasableBannerFVEY.png')}

Set-AdfsWebTheme -TargetName $theme -AdditionalFileResource @{Uri='/adfs/portal/images/NonReleasableBanner.png';path=($path + 'images\NonReleasableBanner.png')}

Set-AdfsWebTheme -TargetName $theme -AdditionalFileResource @{Uri='/adfs/portal/images/UnclassifiedBanner.png';path=($path + 'images\UnclassifiedBanner.png')}

Set-AdfsWebTheme -TargetName $theme -AdditionalFileResource @{Uri='/adfs/portal/images/Dept-Of-Defense-Logo.jpg';path=($path + 'images\Dept-Of-Defense-Logo.jpg')}

Set-AdfsWebTheme -TargetName $theme -AdditionalFileResource @{Uri='/adfs/portal/images/Dept-Of-Defense-Logo_29x29.jpg';path=($path + 'images\Dept-Of-Defense-Logo_29x29.jpg')}

#The following allow the icons that show on the HRD for the options to change
#when using it with the PKI STS there are normally two options,
#Active directory (localsts) and PKI Authenticaiton (idp)
Set-AdfsWebTheme -TargetName $theme -AdditionalFileResource @{Uri='/adfs/portal/images/idp/idp.png';path=($path + 'images\idp\idp.png')}

Set-AdfsWebTheme -TargetName $theme -AdditionalFileResource @{Uri='/adfs/portal/images/idp/localsts.png';path=($path + 'images\idp\localsts.png')}

#load style sheets
$csspath=($path + 'css\style.css')
$bootpath=($path + "css\bootstrap.min.css")
Set-AdfsWebTheme -TargetName $theme -StyleSheet @{path="$csspath"} 
Set-AdfsWebTheme -TargetName $theme -AdditionalFileResource @{Uri='/adfs/portal/css/bootstrap.min.css';path=$bootpath} 

#Apply custom theme to ADFS

Set-AdfsWebConfig -ActiveThemeName $theme

#To revert, use:
Set-AdfsWebConfig -ActiveThemeName default

#Optional values to change such as org name
#NOTE: This value is set by default by using the value from the Federation Service display name that you entered during setup
Set-AdfsGlobalWebContent -CompanyName "AFCENT Federated Login"  

#set Logo, note setting the logo removes the name the above sets.
Set-AdfsWebTheme -TargetName $theme -Logo @{path=($path + "images\USAFCENT_color_300px.png")}  

#Very Optional:
#Set helpdesk link:
Set-AdfsGlobalWebContent -HelpDeskLink https://fs1.contoso.com/help/ -HelpDeskLinkText Help
#Set Privacy Link:
Set-AdfsGlobalWebContent -PrivacyLink https://fs1.contoso.com/privacy/ -PrivacyLinkText Privacy
#Set home link
Set-AdfsGlobalWebContent -HomeLink https://fs1.contoso.com/home/ -HomeLinkText Home

#To set only X claim providers shown per relaying party do the following:
Set-AdfsRelyingPartyTrust -TargetName "RelayingPartyNameHere" -ClaimsProviderName @("PKI","Active Directory")
#The above uses an array of providers, using thier display name, 
#This is useful when you have many claim providers but a given RP only needs to see a subset

#To bypass HRD for intranet users run the following:
Set-AdfsProperties -IntranetUseLocalClaimsProvider $true