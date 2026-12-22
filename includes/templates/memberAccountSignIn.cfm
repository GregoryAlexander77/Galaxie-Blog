<!---
	Members: sign in with Google, Microsoft, GitHub or another OpenID Connect account (2026-11-14). See models/MemberSignIn.cfc.

	Included by signin/google, signin/microsoft, signin/github and signin/oidc (each index.cfm sets memberProvider).
	Each folder is the address registered with that service (its "redirect URI"), so it never changes.

	?start=1 sends the member to the service (returnUrl = the page to come back to, remember=1 = Keep me signed in).
	The service sends them back here with ?code=...&state=..., or ?error=... when they said no.

	Members only: this never signs anyone in to the admin site.
--->
<cfsetting enablecfoutputonly="true">
<cfscript>
	param name="memberProvider" default="";
	memberSignIn = createObject("component", len(application.baseProxyUrl) ? application.baseComponentPath & ".models.MemberSignIn" : "models.MemberSignIn").init();
	provider = memberSignIn.getProvider(memberProvider);
	message = "";
	pending = false;
	returnUrl = application.blogHostUrl & "/";
	if (structIsEmpty(provider)) {
		location(url="#application.blogHostUrl#/", addToken="false");
	}
</cfscript>

<cfif structKeyExists(url, "start")>
	<!--- The returnUrl is checked in MemberSignIn.cfc: only a page on this blog. --->
	<cfscript>
		application.blog.useLanguageOf(url.returnUrl ?: "");
		started = memberSignIn.startUrl(provider.id, url.returnUrl ?: "", (url.remember ?: "") eq "1", (url.again ?: "") eq "1");
		if (started.success) {
			location(url=started.url, addToken="false");
		}
		message = started.message;
	</cfscript>
<cfelseif structKeyExists(url, "code") or structKeyExists(url, "error")>
	<!--- Off while finishing: Microsoft's first sign-in sends an email, and with it on the email template's HTML is dropped (2026-11-15). --->
	<cfsetting enablecfoutputonly="false">
	<cfset finished = memberSignIn.finish(provider.id, url, cgi.http_user_agent, cgi.remote_addr)>
	<cfsetting enablecfoutputonly="true">
	<cfscript>
		returnUrl = finished.returnUrl;
		if (finished.success) {
			location(url=finished.returnUrl, addToken="false");
		}
		message = finished.message;
		// Microsoft's first sign-in: a link was emailed to prove the address (Members.cfc requestAccountLink).
		pending = finished.pending ?: false;
		// Back to their page, where members.js shows "Check your email" in a window (owner 11-15). It's after the # so it never reaches the server.
		if (pending) {
			checkEmailUrl = listFirst(finished.returnUrl, chr(35)) & chr(35) & "memberCheckEmail=" & provider.id;
			location(url=checkEmailUrl, addToken="false");
		}
	</cfscript>
<cfelse>
	<cflocation url="#application.blogHostUrl#/" addToken="false">
</cfif>

<cfscript>
	if (not pending) {
		cfheader(statuscode="400");
	}
</cfscript>
<cfoutput><!doctype html>
<html lang="#encodeForHtmlAttribute(application.blog.getPageLanguage())#">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<meta name="robots" content="noindex">
<title>#encodeForHtml(application.blog.t(pending ? "signin.checkEmailTitle" : "js.signIn"))#</title>
<style>
	body { font-family: Arial, sans-serif; background: ##f4f4f4; color: ##222; margin: 0; padding: 48px 16px; }
	.box { max-width: 520px; margin: 0 auto; background: ##fff; border-radius: 6px; padding: 24px 28px; box-shadow: 0 1px 4px rgba(0,0,0,.15); }
	h1 { font-size: 20px; margin: 0 0 12px; }
	p { line-height: 1.5; }
</style>
</head>
<body>
<div class="box">
	<h1>#encodeForHtml(application.blog.t(pending ? "signin.checkEmailTitle" : "signin.error.heading"))#</h1>
	<p>#encodeForHtml(len(message) ? message : application.blog.t("member.somethingWrong"))#</p>
	<p><a href="#encodeForHtmlAttribute(returnUrl)#">#application.blog.t("member.backToSite")#</a></p>
</div>
</body>
</html></cfoutput>
