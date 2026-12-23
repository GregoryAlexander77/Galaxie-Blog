<cfparam name="url.hashReference" default="">
<!--- No captcha word in this session (2026-12-06), such as a crawler opening the address on its own: not found, rather than an error. --->
<cfif not structKeyExists(session, "captchaText") or not len(session.captchaText)><cfscript>
	cfheader(statuscode="404");
	cfcontent(type="text/plain; charset=utf-8", reset="true");
</cfscript><cfoutput>#application.blog.t("notFound.plain")#</cfoutput><cfabort></cfif>
<!--- Create the image using the hash as the image name --->
<!--- The temporary image gets its own random name (2026-10-14); hashReference only keeps browsers from reusing an old image. --->
<cfscript>
	captchaImageFile = getTempDirectory() & "captcha-" & createUUID() & ".png";
	cfimage(action="captcha", width="300", height="75", text=session.captchaText, fonts="Verdana,Arial,Courier New,Courier", difficulty="medium", destination=captchaImageFile, overwrite="true", format="png");
	// Set the content type so that this file displays the captcha image
	cfcontent(type="image/jpg", file=captchaImageFile, deletefile="true", reset="false");
</cfscript>
