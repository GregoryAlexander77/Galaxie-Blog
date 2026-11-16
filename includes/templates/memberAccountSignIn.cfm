<!---
	Members: sign in with Google, Microsoft, GitHub or another OpenID Connect account (2026-11-14). See common/cfc/MemberSignIn.cfc.

	Included by signin/google, signin/microsoft, signin/github and signin/oidc (each index.cfm sets memberProvider).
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
<cfset pending = false>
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
	<!--- Off while finishing: Microsoft's first sign-in sends an email, and with it on the email template's HTML is dropped (2026-11-15). --->
	<cfsetting enablecfoutputonly="false">
	<cfset finished = memberSignIn.finish(provider.id, url, cgi.http_user_agent, cgi.remote_addr)>
	<cfsetting enablecfoutputonly="true">
	<cfset returnUrl = finished.returnUrl>
	<cfif finished.success>
		<cflocation url="#finished.returnUrl#" addToken="false">
	</cfif>
	<cfset message = finished.message>
	<!--- Microsoft's first sign-in: a link was emailed to prove the address (Members.cfc requestAccountLink). --->
	<cfset pending = finished.pending ?: false>
	<!--- Back to their page, where members.js shows "Check your email" in a window (owner 11-15). It's after the # so it never reaches the server. --->
	<cfif pending>
		<cfset checkEmailUrl = listFirst(finished.returnUrl, chr(35)) & chr(35) & "memberCheckEmail=" & provider.id>
		<cflocation url="#checkEmailUrl#" addToken="false">
	</cfif>
<cfelse>
	<cflocation url="#application.blogHostUrl#/" addToken="false">
</cfif>

<cfif not pending><cfheader statuscode="400"></cfif>
<cfoutput><!doctype html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<meta name="robots" content="noindex">
<title>#pending ? "Check your email" : "Sign in"#</title>
<style>
	body { font-family: Arial, sans-serif; background: ##f4f4f4; color: ##222; margin: 0; padding: 48px 16px; }
	.box { max-width: 520px; margin: 0 auto; background: ##fff; border-radius: 6px; padding: 24px 28px; box-shadow: 0 1px 4px rgba(0,0,0,.15); }
	h1 { font-size: 20px; margin: 0 0 12px; }
	p { line-height: 1.5; }
</style>
</head>
<body>
<div class="box">
	<h1>#pending ? "Check your email" : "You couldn't be signed in"#</h1>
	<p>#encodeForHtml(len(message) ? message : "Something went wrong. Please try again.")#</p>
	<p><a href="#encodeForHtmlAttribute(returnUrl)#">Go back to the site</a></p>
</div>
</body>
</html></cfoutput>
