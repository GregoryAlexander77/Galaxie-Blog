<!---
	Windows sign-in for members (2026-11-19, owner, members-only step 5): people in the domain sign in to the SITE as readers, never
	as admin users. In the same folder as index.cfm, so IIS's Windows Authentication covers it too. See WindowsSignIn.cfc signInMember.

	SECURITY: as index.cfm, the name comes only from the servlet request (getRemoteUser) or, on Adobe ColdFusion, GetAuthUser(),
	never from the cgi scope. returnUrl only ever brings them back to a page on this site.
--->
<cfsetting enablecfoutputonly="true">
<cfset windowsName = "">
<cftry>
	<cfset windowsName = getPageContext().getRequest().getRemoteUser() ?: "">
	<cfcatch type="any"></cfcatch>
</cftry>
<cfif not len(windowsName) and application.serverProduct neq "Lucee">
	<cfset windowsName = getAuthUser()>
</cfif>
<cfif not structKeyExists(application, "signIn")>
	<cfset application.signIn = createObject("component", len(application.baseProxyUrl) ? application.baseComponentPath & ".common.cfc.SignIn" : "common.cfc.SignIn").init()>
</cfif>
<cfset windows = createObject("component", len(application.baseProxyUrl) ? application.baseComponentPath & ".common.cfc.WindowsSignIn" : "common.cfc.WindowsSignIn").init(application.signIn)>

<!--- Only a page on this site: a path from the root, not //elsewhere or a full address. --->
<cfset returnTo = trim(URL.returnUrl ?: "")>
<cfif not reFind("^/[^/\\]", returnTo) or findNoCase("://", returnTo)>
	<cfset returnTo = application.baseUrl & "/">
</cfif>

<cfset result = windows.signInMember(windowsName, cgi.remote_addr, cgi.http_user_agent)>
<cfif result.success>
	<cflocation url="#returnTo#" addToken="false">
</cfif>
<cfheader statuscode="403">
<cfoutput><!doctype html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<meta name="robots" content="noindex">
<title>Windows sign-in</title>
<style>
	body { font-family: Arial, sans-serif; background: ##f4f4f4; color: ##222; margin: 0; padding: 48px 16px; }
	.box { max-width: 520px; margin: 0 auto; background: ##fff; border-radius: 6px; padding: 24px 28px; box-shadow: 0 1px 4px rgba(0,0,0,.15); }
	h1 { font-size: 20px; margin: 0 0 12px; }
	p { line-height: 1.5; }
</style>
</head>
<body>
<div class="box">
	<h1>You couldn't be signed in with Windows</h1>
	<p>#encodeForHtml(result.message)#</p>
	<p>If you run this site, you can <a href="#encodeForHtmlAttribute(application.baseUrl & '/admin/')#">sign in to the administrative site</a>.</p>
</div>
</body>
</html></cfoutput>
