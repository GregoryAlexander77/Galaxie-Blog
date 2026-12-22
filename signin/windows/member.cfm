<!---
	Windows sign-in for members (2026-11-19, owner, members-only step 5): people in the domain sign in to the SITE as readers, never
	as admin users. In the same folder as index.cfm, so IIS's Windows Authentication covers it too. See WindowsSignIn.cfc signInMember.

	SECURITY: as index.cfm, the name comes only from the servlet request (getRemoteUser) or, on Adobe ColdFusion, GetAuthUser(),
	never from the cgi scope. returnUrl only ever brings them back to a page on this site.
--->
<cfsetting enablecfoutputonly="true">
<cfscript>
	windowsName = "";
	try {
		windowsName = getPageContext().getRequest().getRemoteUser() ?: "";
	} catch (any cfcatch) {
	}
	if (not len(windowsName) and application.serverProduct neq "Lucee") {
		windowsName = getAuthUser();
	}
	if (not structKeyExists(application, "signIn")) {
		application.signIn = createObject("component", len(application.baseProxyUrl) ? application.baseComponentPath & ".models.SignIn" : "models.SignIn").init();
	}
	windows = createObject("component", len(application.baseProxyUrl) ? application.baseComponentPath & ".models.WindowsSignIn" : "models.WindowsSignIn").init(application.signIn);
	// Only a page on this site: a path from the root, not //elsewhere or a full address.
	returnTo = trim(URL.returnUrl ?: "");
	if (not reFind("^/[^/\\]", returnTo) or findNoCase("://", returnTo)) {
		returnTo = application.baseUrl & "/";
	}
	application.blog.useLanguageOf(URL.returnUrl ?: "");
	result = windows.signInMember(windowsName, cgi.remote_addr, cgi.http_user_agent);
	if (result.success) {
		location(url=returnTo, addToken="false");
	}
	cfheader(statuscode="403");
</cfscript>
<cfoutput><!doctype html>
<html lang="#encodeForHtmlAttribute(application.blog.getPageLanguage())#">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<meta name="robots" content="noindex">
<title>#encodeForHtml(application.blog.t("signin.error.windowsTitle"))#</title>
<style>
	body { font-family: Arial, sans-serif; background: ##f4f4f4; color: ##222; margin: 0; padding: 48px 16px; }
	.box { max-width: 520px; margin: 0 auto; background: ##fff; border-radius: 6px; padding: 24px 28px; box-shadow: 0 1px 4px rgba(0,0,0,.15); }
	h1 { font-size: 20px; margin: 0 0 12px; }
	p { line-height: 1.5; }
</style>
</head>
<body>
<div class="box">
	<h1>#encodeForHtml(application.blog.t("signin.error.windowsHeading"))#</h1>
	<p>#encodeForHtml(result.message)#</p>
	<p>#replace(encodeForHtml(application.blog.t("signin.error.windowsOwner")), encodeForHtml("{link}"), '<a href="' & encodeForHtmlAttribute(application.baseUrl & "/admin/") & '">' & encodeForHtml(application.blog.t("signin.error.windowsOwnerLink")) & "</a>")#</p>
</div>
</body>
</html></cfoutput>
