// Copyright (c) Microsoft Corporation.  All rights reserved.

// This file contains several workarounds on inconsistent browser behaviors that administrators may customize.
"use strict";

// iPhone email friendly keyboard does not include "\" key, use regular keyboard instead.
// Note change input type does not work on all versions of all browsers.
if (navigator.userAgent.match(/iPhone/i) != null) {
    var emails = document.querySelectorAll("input[type='email']");
    if (emails) {
        for (var i = 0; i < emails.length; i++) {
            emails[i].type = 'text';
        }
    }
}

// In the CSS file we set the ms-viewport to be consistent with the device dimensions, 
// which is necessary for correct functionality of immersive IE. 
// However, for Windows 8 phone we need to reset the ms-viewport's dimension to its original
// values (auto), otherwise the viewport dimensions will be wrong for Windows 8 phone.
// Windows 8 phone has agent string 'IEMobile 10.0'
if (navigator.userAgent.match(/IEMobile\/10\.0/)) {
    var msViewportStyle = document.createElement("style");
    msViewportStyle.appendChild(
        document.createTextNode(
            "@-ms-viewport{width:auto!important}"
        )
    );
    msViewportStyle.appendChild(
        document.createTextNode(
            "@-ms-viewport{height:auto!important}"
        )
    );
    document.getElementsByTagName("head")[0].appendChild(msViewportStyle);
}

// If the innerWidth is defined, use it as the viewport width.
if (window.innerWidth && window.outerWidth && window.innerWidth !== window.outerWidth) {
    var viewport = document.querySelector("meta[name=viewport]");
    viewport.setAttribute('content', 'width=' + window.innerWidth + ', initial-scale=1.0, user-scalable=1');
}

// Gets the current style of a specific property for a specific element.
function getStyle(element, styleProp) {
    var propStyle = null;

    if (element && element.currentStyle) {
        propStyle = element.currentStyle[styleProp];
    }
    else if (element && window.getComputedStyle) {
        propStyle = document.defaultView.getComputedStyle(element, null).getPropertyValue(styleProp);
    }

    return propStyle;
}

// The script below is used for downloading the illustration image 
// only when the branding is displaying. This script work together
// with the code in PageBase.cs that sets the html inline style
// containing the class 'illustrationClass' with the background image.
var computeLoadIllustration = function () {
    var branding = document.getElementById("branding");
    var brandingDisplay = getStyle(branding, "display");
    var brandingWrapperDisplay = getStyle(document.getElementById("brandingWrapper"), "display");

    if (brandingDisplay && brandingDisplay !== "none" &&
        brandingWrapperDisplay && brandingWrapperDisplay !== "none") {
        var newClass = "illustrationClass";

        if (branding.classList && branding.classList.add) {
            branding.classList.add(newClass);
        } else if (branding.className !== undefined) {
            branding.className += " " + newClass;
        }
        if (window.removeEventListener) {
            window.removeEventListener('load', computeLoadIllustration, false);
            window.removeEventListener('resize', computeLoadIllustration, false);
        }
        else if (window.detachEvent) {
            window.detachEvent('onload', computeLoadIllustration);
            window.detachEvent('onresize', computeLoadIllustration);
        }
    }
};

if (window.addEventListener) {
    window.addEventListener('resize', computeLoadIllustration, false);
    window.addEventListener('load', computeLoadIllustration, false);
}
else if (window.attachEvent) {
    window.attachEvent('onresize', computeLoadIllustration);
    window.attachEvent('onload', computeLoadIllustration);
}

// Function to change illustration image. Usage example below.
function SetIllustrationImage(imageUri) {
    var illustrationImageClass = '.illustrationClass {background-image:url(' + imageUri + ');}';

    var css = document.createElement('style');
    css.type = 'text/css';

    if (css.styleSheet) css.styleSheet.cssText = illustrationImageClass;
    else css.appendChild(document.createTextNode(illustrationImageClass));

    document.getElementsByTagName("head")[0].appendChild(css);
}

// Example to change illustration image on HRD page after adding the image to active theme:
// PSH> Set-AdfsWebTheme -TargetName <activeTheme> -AdditionalFileResource @{uri='/adfs/portal/images/hrd.jpg';path='.\hrd.jpg'}
//
//if (typeof HRD != 'undefined') {
//    SetIllustrationImage('/adfs/portal/images/hrd.jpg');
//}

(function () {
    function applyCustomBranding() {
        if (document.getElementById('dodWarning')) {
            return;
        }

        var wrapper = document.getElementById('brandingWrapper');
        var content = document.getElementById('contentWrapper');
        if (!wrapper || !content) {
            console.error('AD FS custom branding requires brandingWrapper and contentWrapper.');
            return;
        }

        var stylesheet = document.createElement('link');
        stylesheet.rel = 'stylesheet';
        stylesheet.href = '/adfs/portal/css/branding.css';
        stylesheet.onerror = function () {
            console.error('Unable to load the AD FS custom branding stylesheet.');
        };
        document.getElementsByTagName('head')[0].appendChild(stylesheet);

        var warning = document.createElement('section');
        warning.id = 'dodWarning';
        warning.setAttribute('aria-labelledby', 'dodWarningHeading');
        warning.setAttribute('lang', 'en');
        warning.setAttribute('dir', 'ltr');
        warning.innerHTML =
            '<img src="/adfs/portal/images/Dept-Of-Defense-Logo.jpg" ' +
                'class="dodLogo" alt="U.S. Department of Defense" />' +
            '<div class="dodWarningContents">' +
                '<h2 id="dodWarningHeading">US Department Of Defense Warning Statement</h2>' +
                '<p>You are accessing a U.S. Government (USG) Information System (IS) that is provided ' +
                    'for USG-authorized use only.</p>' +
                '<p>By using this IS, you consent to the following conditions:</p>' +
                '<ul>' +
                    '<li>The USG routinely intercepts and monitors communication on this IS for the purpose ' +
                        'including, but not limited to, penetration testing, COMSEC monitoring, network operations ' +
                        'and defense, personnel misconduct (PM), law enforcement (LE), and counterintelligence ' +
                        '(CI) investigations.</li>' +
                    '<li>At any time, the USG may inspect and seize data stored on this IS.</li>' +
                    '<li>Communications using, or data stored on, this IS are not private, are subject to ' +
                        'routine monitoring, interception, and search, and may be disclosed or used for any ' +
                        'USG authorized purpose.</li>' +
                    '<li>This IS includes security measures (e.g. authentication and access controls) to ' +
                        'protect USG interests -- not for your personal benefit or privacy.</li>' +
                    '<li>Notwithstanding the above, using this IS does not consent to PM, LE or CI investigative ' +
                        'searching or monitoring of the content of privileged communications, or work product, ' +
                        'related to personal representation or services by attorneys, psychotherapists, or ' +
                        'clergy, and their assistants. Such communications and work product are private and ' +
                        'confidential.</li>' +
                '</ul>' +
            '</div>';
        wrapper.appendChild(warning);
        document.documentElement.classList.add('customBranding2022');
    }

    if (document.readyState === 'loading') {
        document.addEventListener('DOMContentLoaded', applyCustomBranding, false);
    } else {
        applyCustomBranding();
    }
}());