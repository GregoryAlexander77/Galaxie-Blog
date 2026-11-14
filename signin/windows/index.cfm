<!---
	Windows sign-in (2026-11-13, Sign-in options step 2). See common/cfc/WindowsSignIn.cfc.

	IIS setup: in IIS Manager, select this folder (signin/windows), open Authentication, turn Windows Authentication ON and
	Anonymous Authentication OFF. Only this folder: the rest of the blog stays public. The browser then signs in here with the
	person's Windows account, and IIS passes the name on (DOMAIN\user).

	SECURITY: the name is read only from the servlet request (getRemoteUser) or, on Adobe ColdFusion, GetAuthUser(). Never from
	the cgi scope: on Adobe ColdFusion a visitor can set cgi.remote_user, cgi.auth_user and cgi.auth_type by sending headers
	named Remote-User, Auth-User and Auth-Type (tested 2026-11-13), so they prove nothing.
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
<cfset result = windows.signIn(windowsName, cgi.remote_addr, cgi.http_user_agent)>

<cfif result.success>
	<cflocation url="#application.baseUrl#/admin/" addToken="false">
</cfif>

<!--- Not signed in: say why, with a way back to the password sign-in. --->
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
	<p>You can still <a href="#encodeForHtmlAttribute(application.baseUrl & '/admin/')#">sign in with your user name and password</a>.</p>
</div>
</body>
</html></cfoutput>
