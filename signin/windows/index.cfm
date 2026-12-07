<!---
	Windows sign-in (2026-11-13, Sign-in options step 2). See common/cfc/WindowsSignIn.cfc.

	IIS setup: in IIS Manager, select this folder (signin/windows), open Authentication, turn Windows Authentication ON and
	Anonymous Authentication OFF. Only this folder: the rest of the blog stays public. The browser then signs in here with the
	person's Windows account, and IIS passes the name on (DOMAIN\user).

	SECURITY: the name is read only from the servlet request (getRemoteUser) or, on Adobe ColdFusion, GetAuthUser(). Never from
	the cgi scope: on Adobe ColdFusion a visitor can set cgi.remote_user, cgi.auth_user and cgi.auth_type by sending headers
	named Remote-User, Auth-User and Auth-Type (tested 2026-11-13), so they prove nothing.

	Simple mode (2026-11-14): when nobody has this Windows account yet and the blog lets new people ask for access, this page
	shows a short form (first name, last name, email). Sending it makes a user with no roles, so nothing opens until an
	Administrator gives them a role in Users. The Windows account always comes from IIS, never from the form.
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

<cfset showForm = false>
<cfset formError = "">
<cfset heading = "You couldn't be signed in with Windows">
<cfset requestFirstName = "">
<cfset requestLastName = "">
<cfset requestEmail = "">

<cfif cgi.request_method eq "POST" and structKeyExists(form, "requestAccess")>
	<!--- The first-time form was sent. --->
	<cfset requestFirstName = left(trim(form.firstName ?: ""), 125)>
	<cfset requestLastName = left(trim(form.lastName ?: ""), 125)>
	<cfset requestEmail = left(trim(form.email ?: ""), 255)>
	<cfif not csrfVerifyToken(form.csrfToken ?: "", "windowsRequest")>
		<cfset showForm = true>
		<cfset heading = "Welcome">
		<cfset formError = "The form had expired. Please send it again.">
	<cfelse>
		<cfset result = windows.requestAccess(windowsName, requestFirstName, requestLastName, requestEmail)>
		<cfif result.success>
			<cfset heading = "Thanks">
		<cfelseif windows.allowsRequests()>
			<cfset showForm = true>
			<cfset heading = "Welcome">
			<cfset formError = result.message>
		</cfif>
	</cfif>
<cfelse>
	<cfset result = windows.signIn(windowsName, cgi.remote_addr, cgi.http_user_agent)>
	<cfif result.success>
		<cflocation url="#application.baseUrl#/admin/" addToken="false">
	</cfif>
	<cfif result.canRequest ?: false>
		<cfset showForm = true>
		<cfset heading = "Welcome">
	</cfif>
</cfif>

<cfif not showForm and heading neq "Thanks">
	<cfheader statuscode="403">
</cfif>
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
	label { display: block; margin: 12px 0 4px; font-weight: bold; }
	input[type=text], input[type=email] { width: 100%; box-sizing: border-box; padding: 8px; font-size: 15px; border: 1px solid ##bbb; border-radius: 4px; }
	button { margin-top: 18px; padding: 9px 18px; font-size: 15px; border: 0; border-radius: 4px; background: ##2a6fb0; color: ##fff; cursor: pointer; }
	.error { color: ##a40000; }
</style>
</head>
<body>
<div class="box">
	<h1>#encodeForHtml(heading)#</h1>
<cfif showForm>
	<p>This is the first time you've signed in here with your Windows account (#encodeForHtml(windowsName)#). Please tell us who you are. The blog's administrator will be told, and you'll be able to sign in once they've given you access.</p>
	<cfif len(formError)><p class="error">#encodeForHtml(formError)#</p></cfif>
	<form method="post" action="#encodeForHtmlAttribute(application.baseUrl & '/signin/windows/')#">
		<input type="hidden" name="requestAccess" value="1">
		<input type="hidden" name="csrfToken" value="#encodeForHtmlAttribute(csrfGenerateToken('windowsRequest', false))#">
		<label for="firstName">First name</label>
		<input type="text" id="firstName" name="firstName" maxlength="125" required autocomplete="given-name" value="#encodeForHtmlAttribute(requestFirstName)#">
		<label for="lastName">Last name</label>
		<input type="text" id="lastName" name="lastName" maxlength="125" required autocomplete="family-name" value="#encodeForHtmlAttribute(requestLastName)#">
		<label for="email">Email</label>
		<input type="email" id="email" name="email" maxlength="255" required autocomplete="email" value="#encodeForHtmlAttribute(requestEmail)#">
		<button type="submit">Send</button>
	</form>
<cfelse>
	<p>#encodeForHtml(result.message)#</p>
	<cfif heading neq "Thanks">
	<p>You can still <a href="#encodeForHtmlAttribute(application.baseUrl & '/admin/')#">sign in with your user name and password</a>.</p>
	</cfif>
</cfif>
</div>
</body>
</html></cfoutput>
