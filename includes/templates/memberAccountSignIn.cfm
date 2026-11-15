<!---
	Members: sign in with Google, Microsoft or another OpenID Connect account (2026-11-14). See common/cfc/MemberSignIn.cfc.

	Included by signin/google/index.cfm, signin/microsoft/index.cfm and signin/oidc/index.cfm, which set memberProvider.
	Each folder is the address registered with that service (its "redirect URI"), so it never changes.

	?start=1 sends the member to the service (returnUrl = the page to come back to, remember=1 = Keep me signed in).
	The service sends them back here with ?code=...&state=..., or ?error=... when they said no.

	Members only: this never signs anyone in to the admin site.
--->
<cfsetting enablecfoutputonly="true">
<cfparam name="memberProvider" default="">
<cfset memberSignIn = createObject("component", len(application.baseProxyUrl) ? application.baseComponentPath & ".common.cfc.MemberSignIn" : "common.cfc.MemberSignIn").init()>
<cfset provider = memberSignIn.getProvider(memberProvider)>
<cfset message = "">
<cfset returnUrl = application.blogHostUrl & "/">

<cfif structIsEmpty(provider)>
	<cflocation url="#application.blogHostUrl#/" addToken="false">
</cfif>

<cfif structKeyExists(url, "start")>
	<!--- The returnUrl is checked in MemberSignIn.cfc: only a page on this blog. --->
	<cfset started = memberSignIn.startUrl(provider.id, url.returnUrl ?: "", (url.remember ?: "") eq "1")>
	<cfif started.success>
		<cflocation url="#started.url#" addToken="false">
	</cfif>
	<cfset message = started.message>
<cfelseif structKeyExists(url, "code") or structKeyExists(url, "error")>
	<cfset finished = memberSignIn.finish(provider.id, url, cgi.http_user_agent)>
	<cfset returnUrl = finished.returnUrl>
	<cfif finished.success>
		<cflocation url="#finished.returnUrl#" addToken="false">
	</cfif>
	<cfset message = finished.message>
<cfelse>
	<cflocation url="#application.blogHostUrl#/" addToken="false">
</cfif>

<cfheader statuscode="400">
<cfoutput><!doctype html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<meta name="robots" content="noindex">
<title>Sign in</title>
<style>
	body { font-family: Arial, sans-serif; background: ##f4f4f4; color: ##222; margin: 0; padding: 48px 16px; }
	.box { max-width: 520px; margin: 0 auto; background: ##fff; border-radius: 6px; padding: 24px 28px; box-shadow: 0 1px 4px rgba(0,0,0,.15); }
	h1 { font-size: 20px; margin: 0 0 12px; }
	p { line-height: 1.5; }
</style>
</head>
<body>
<div class="box">
	<h1>You couldn't be signed in</h1>
	<p>#encodeForHtml(len(message) ? message : "Something went wrong. Please try again.")#</p>
	<p><a href="#encodeForHtmlAttribute(returnUrl)#">Go back to the site</a></p>
</div>
</body>
</html></cfoutput>
