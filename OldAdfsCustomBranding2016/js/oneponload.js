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

/* just for testing, remove when deployed
// If the innerWidth is defined, use it as the viewport width.
if (window.innerWidth && window.outerWidth && window.innerWidth !== window.outerWidth) {
    var viewport = document.querySelector("meta[name=viewport]");
    viewport.setAttribute('content', 'width=' + window.innerWidth + ', initial-scale=1.0, user-scalable=1');
}

*/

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

/////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
//Customized from here onward
////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////

var releaseable = "notsetnobanner"; //set to "Value in url that indicates releaseable, for example app.rel.command.mil" if you want to show purple banners
var nonReleaseable = "notsetnobanner"; //set to "Value in url that indicates nonreleaseable, for example app.nonrel.command.mil" if you want to show red banners
var unClassified = "none"; //Set to "unclassified" if you want to show green banners, set to "none" to not show any banners
var loginarea = null;

//The following is part of dynamic loading of CSS and JS
function loadjscssfile(filename, filetype,callback) {
  if (filetype == "js") { //if filename is a external JavaScript file
    // alert('called');
    var fileref = document.createElement('script')
    fileref.setAttribute("type", "text/javascript")
    fileref.setAttribute("src", filename)
  } else if (filetype == "css") { //if filename is an external CSS file
    var fileref = document.createElement("link")
    fileref.setAttribute("rel", "stylesheet")
    fileref.setAttribute("type", "text/css")
    fileref.setAttribute("href", filename)
  }
  if (typeof fileref != "undefined")
	{
    		document.getElementsByTagName("head")[0].appendChild(fileref);
		if(callback)
		{
		  fileref.onload = function(){
			callback();
		  }
		}
	}
}

//Load up all the JS and CSS 
loadjscssfile("/adfs/portal/script/jquery-1.10.2.min.js","js",jQueryLoaded);
loadjscssfile("/adfs/portal/css/bootstrap.min.css","css");
loadjscssfile("/adfs/portal/script/bootstrap.min.js","js");


//The following is the string to be injected onto the page

var html = "<header><div id='siteClassificationTop' class='none'></div></header> \
<div class='page'> \
            <div id='mainContentDiv'> \
                <div id='mainContentContents'> \
                    <img src='/adfs/portal/images/Dept-Of-Defense-Logo.jpg' class='Logo' /> \
                    <div id='disclaimerDiv'> \
                        <div id='disclaimerContents'> \
                            <h3> \
                                US DEPARTMENT OF DEFENSE WARNING STATEMENT \
                            </h3> \
                            <p><h4> \
                                You are accessing a U.S. Government (USG) Information System (IS) that is provided \
                                for USG-authorized use only. \
                            </h4></p> \
                            <p><h5> \
                                By using this IS, you consent to the following conditions: \
                            </h5></p> \
                             \
                            <ul> \
                                <li>The USG routinely intercepts and monitors communication on this IS for the purpose \
                                    including, but not limited to, penetration testing, COMSEC monitoring, network operations \
                                    and defense, personnel misconduct (PM), law enforcement (LE), and counterintelligence \
                                    (CI) investigations.</li> \
                                <li>At any time, the USG may inspect and seize data stored on this IS. </li> \
                                <li>Communications using, or data stored on, this IS are not private, are subject to \
                                    routine monitoring, interception, and search, and may be disclosed or used for any \
                                    USG authorized purpose.</li> \
                                <li>This IS includes security measures (e.g. authentication and access controls) to \
                                    protect USG interests -- not for your personal benefit or privacy.</li> \
                                <li>Notwithstanding the above, using this IS does not consent to PM, LE or CI investigative \
                                    searching or monitoring of the content of privileged communications, or work product, \
                                    related to personal representation or services by attorneys, psychotherapists, or \
                                    clergy, and their assistants. Such communications and work product are private and \
                                    confidential. </li> \
                            </ul> \
                        </div> \
                    </div>  \
                </div> \
            </div> \
            <div class='clear'></div> \
<div>  \
<footer><div id='siteClassificationBottom' class='none'></div></footer> ";  

//The Following loads when the content is finished loading, else elements might be missing and this code would fail.

document.addEventListener('DOMContentLoaded', function() {	

	//Remove the branding element, as it doesn't work for our needs and causes intruptions 
	var element = document.getElementById("branding");
	element.parentNode.removeChild(element);
	document.getElementById("brandingWrapper").innerHTML = html;

	//$(document).ready(function () {
	//	jQueryLoaded()
	//});
}, false);

//this is the call back for when its loaded
function jQueryLoaded()
{
//on load, the following runs to resize as well as define the footer and header banners

                var documentHeight = $(window).height();
                var classificationHeight = 40;
                $('#mainContentDiv').height(documentHeight - classificationHeight);

                $(window).resize(function () {
                    var documentHeight = $(window).height();
                    var classificationHeight = 40;
                    $('#mainContentDiv').height(documentHeight - classificationHeight);
                });
                    
                var selectedValue = "";
		var url = "";
		if(this)
		{
		  url = this.URL.toString();
		}else if (location.href)
		{
		  url = location.href;
		}
                if (url.toString().indexOf(nonReleaseable, 0) > 0) { selectedValue = "nonreleasable" }  
                else if (url.toString().indexOf(releaseable, 0) > 0) { selectedValue = "releasable" }
                else { selectedValue = unClassified  }

                    $("#siteClassificationTop").removeClass().addClass(selectedValue);
                    $("#siteClassificationBottom").removeClass().addClass(selectedValue);
                   
		    var contentclass = selectedValue + "content";
		    $("#content").removeClass().addClass(contentclass);
    
    //only if no claim providers 
    //this gets the login form (login/pwd and submit button)
    loginarea = $("#loginForm");
    loginarea.hide();

    //this gets the "you can login with an x.509 certificate" link
    var cac = $("#CertificateAuthentication");
    cac.html("<img class='idp' src='/adfs/portal/images/idp/idp.png'> <strong>CAC/PKI Login</strong>");

    //This adds the text under the PKI login option
    cac.after("Select Email Certificate")

    //get the div of the login msg in order to inject in the right spot
    var loginmsg = $("#loginMessage");

    //change the message of the text
    loginmsg.html("<strong>Sign in with one of these accounts</strong>")

    //now need to inject div to show login/pwd logo
    loginmsg.after("<a class='actionLink' href='#' onclick='loginarea.toggle()'><img src='/adfs/portal/images/idp/localsts.png'><strong> User Name/Password</strong></a>");

    //add some text above the login/pwd boxes
    var usernamearea = $("#userNameArea");
    usernamearea.before("<div>Please enter your username and password</div>");

    //Note The above will make the changes required
}


