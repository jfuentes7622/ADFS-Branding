@{
    StyleSheet = 'css\style.css'
    RTLStyleSheet = 'css\style.rtl.css'
    OnLoadScript = 'script\onload.js'
    Logo = 'images\USAFCENT_color_300px.png'
    Illustration = 'illustration\background.jpg'
    AdditionalFileResources = @(
        @{ Uri = '/adfs/portal/css/branding.css'; Path = 'css\branding.css' }
        @{ Uri = '/adfs/portal/illustration/background.jpg'; Path = 'illustration\background.jpg' }
        @{ Uri = '/adfs/portal/images/Dept-Of-Defense-Logo.jpg'; Path = 'images\Dept-Of-Defense-Logo.jpg' }
        @{ Uri = '/adfs/portal/images/idp/idp.png'; Path = 'images\idp\idp.png' }
        @{ Uri = '/adfs/portal/images/idp/localsts.png'; Path = 'images\idp\localsts.png' }
        @{ Uri = '/adfs/portal/images/idp/otherorganizations.png'; Path = 'images\idp\otherorganizations.png' }
    )
}
